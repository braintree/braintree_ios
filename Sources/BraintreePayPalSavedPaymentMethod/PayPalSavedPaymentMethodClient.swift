import Foundation

#if canImport(BraintreeCore)
import BraintreeCore
#endif

#if canImport(BraintreePayPal)
@_spi(BraintreePayPalSavedPaymentMethod) import BraintreePayPal
#endif

/// Fetches what to display for a buyer's vaulted PayPal payment method: the funding instrument PayPal will charge, and the
/// Pay Later message that accompanies it.
final class PayPalSavedPaymentMethodClient {

    // MARK: - Internal Properties

    /// Exposed for testing to get the instance of BTAPIClient
    var apiClient: BTAPIClient

    /// Exposed for testing to inject a mock BTPayPalClient
    var payPalClient: BTPayPalClient

    /// A new ID for each render of the component, sent on the FI fetch and on every analytics event so they can be
    /// linked with PayPal's own events. Created once because the view model, and so this client, lives for one render.
    let buttonSessionID = UUID().uuidString.replacingOccurrences(of: "-", with: "")

    // MARK: - Private Properties

    /// PayPal's reason when the buyer's billing agreement has no funding instrument it can charge.
    private static let addInstrumentRequiredReason = "ADD_INSTRUMENT_REQUIRED"

    // MARK: - Initializer

    /// Creates a `PayPalSavedPaymentMethodClient`
    /// - Parameters:
    ///   - authorization: A client token generated with the buyer's payment method ID. A tokenization key
    ///     cannot be used — it carries no `paymentMethodIdJwt`, so the saved funding instrument cannot be resolved.
    ///   - universalLink: The URL used for the PayPal app switch flow.
    ///   - fallbackURLScheme: A custom URL scheme used if the universal link fails.
    init(authorization: String, universalLink: URL, fallbackURLScheme: String? = nil) {
        self.apiClient = BTAPIClient(authorization: authorization)
        self.payPalClient = BTPayPalClient(
            authorization: authorization,
            universalLink: universalLink,
            fallbackURLScheme: fallbackURLScheme
        )
    }

    // MARK: - Internal Methods

    /// Fetches the funding instrument details for a vaulted PayPal payment method.
    /// - Parameters:
    ///   - fundingInstrumentType: Which funding instrument to resolve. `buyerDefaultBillingAgreement` uses the payment
    ///     method ID JWT carried by the client token; `buyerUpdatedBillingAgreement` requires `orderID`.
    ///   - orderID: The approved checkout order ID. Required for `buyerUpdatedBillingAgreement` and ignored otherwise.
    ///   - merchantAccountID: Optional. A non-default merchant account to resolve the funding instrument against. Applies to
    ///     both fetch types and is omitted from the request when nil, so the default merchant account is used.
    /// - Returns: A `PayPalSavedPaymentMethodSummary` describing what to display for the buyer
    /// - Throws: A `PayPalSavedPaymentMethodError` if the request cannot be built or the response cannot be parsed
    /// - Note: Requires a client token. Throws `PayPalSavedPaymentMethodError.invalidAuthorization` when initialized
    ///   with a tokenization key, which carries no `paymentMethodIdJwt`.
    func fetchPaymentMethod(
        fundingInstrumentType: PayPalFundingInstrumentFetchType,
        orderID: String? = nil,
        merchantAccountID: String? = nil
    ) async throws -> PayPalSavedPaymentMethodSummary {
        try validateClientToken()

        // The API rejects the request unless exactly the identity field matching the fetch type is sent.
        let parameters: PayPalFundingInstrumentDetailsGraphQLBody

        switch fundingInstrumentType {
        case .buyerDefaultBillingAgreement:
            parameters = PayPalFundingInstrumentDetailsGraphQLBody(
                fundingInstrumentType: fundingInstrumentType,
                buttonSessionID: buttonSessionID,
                paymentMethodIDJWT: try paymentMethodIDJWT(),
                orderID: nil,
                merchantAccountID: merchantAccountID
            )
        case .buyerUpdatedBillingAgreement:
            guard let orderID else {
                throw PayPalSavedPaymentMethodError.missingOrderID
            }

            parameters = PayPalFundingInstrumentDetailsGraphQLBody(
                fundingInstrumentType: fundingInstrumentType,
                buttonSessionID: buttonSessionID,
                paymentMethodIDJWT: nil,
                orderID: orderID,
                merchantAccountID: merchantAccountID
            )
        }

        let (body, _) = try await apiClient.post("", parameters: parameters, httpType: .graphQLAPI)

        guard let body else {
            throw PayPalSavedPaymentMethodError.emptyBodyReturned
        }

        guard let summary = PayPalSavedPaymentMethodSummary(json: body["data"]["paypalFundingInstrumentDetails"]) else {
            throw PayPalSavedPaymentMethodError.failedToParseSummary
        }

        return summary
    }

    /// Whether a `fetchPaymentMethod` error means the buyer must add a funding instrument before PayPal can charge them.
    /// PayPal's reason is the GraphQL error message, which is kept in the error's JSON body.
    static func isAddInstrumentRequired(_ error: Error) -> Bool {
        guard let body = (error as NSError).userInfo[BTCoreConstants.jsonResponseBodyKey] as? BTJSON else {
            return false
        }
        return errorMessages(in: body).contains(addInstrumentRequiredReason)
    }

    /// Fetches the PayPal Pay Later message to display alongside the funding instrument.
    /// - Parameters:
    ///   - amount: The order amount the message is calculated from, for example `"55.00"`.
    ///   - currencyCode: The ISO-4217 currency code for `amount`, for example `"USD"`.
    /// - Returns: A `PayPalCreditMessagingResult` describing the message to render
    /// - Throws: A `PayPalSavedPaymentMethodError` if the request cannot be built or PayPal returns no message
    /// - Note: The message is additive. Callers are expected to hide the row when this throws rather than fail checkout.
    /// - Note: Requires a client token. Throws `PayPalSavedPaymentMethodError.invalidAuthorization` when initialized
    ///   with a tokenization key, since the PayPal API rail authenticates with the client token's bearer.
    func fetchCreditPresentmentMessages(
        amount: String,
        currencyCode: String
    ) async throws -> PayPalCreditMessagingResult {
        try validateClientToken()

        let parameters = PayPalCreditMessagingPOSTBody(amount: amount, currencyCode: currencyCode)

        let (body, _) = try await apiClient.post(
            "/v2/credit/fetch-presentment-messages",
            parameters: parameters,
            httpType: .payPalAPI
        )

        guard let body else {
            throw PayPalSavedPaymentMethodError.emptyBodyReturned
        }

        guard let result = PayPalCreditMessagingResult(json: body) else {
            throw PayPalSavedPaymentMethodError.missingPreferredMessage
        }

        return result
    }

    /// Tokenizes the edit of the buyer's funding instrument through the PayPal paysheet.
    /// - Parameter request: The checkout request to tokenize.
    /// - Returns: The tokenized `BTPayPalAccountNonce`. Its `paymentID` is the approved checkout order ID,
    ///   which callers pass to `fetchPaymentMethod(fundingInstrumentType: .buyerUpdatedBillingAgreement, orderID:)`.
    /// - Throws: `PayPalSavedPaymentMethodError.invalidAuthorization` or `.missingPaymentMethodIDJWT` before the paysheet
    ///   opens, since without the JWT PayPal would run a plain checkout instead of an edit.
    func editFundingInstrument(request: BTPayPalCheckoutRequest) async throws -> BTPayPalAccountNonce {
        _ = try paymentMethodIDJWT()

        return try await request.withEditBillingAgreement(buttonSessionID: buttonSessionID) {
            try await payPalClient.tokenize(request)
        }
    }

    // MARK: - Private Methods

    /// The top-level message and every field error's message, including nested ones.
    private static func errorMessages(in body: BTJSON) -> [String] {
        let topLevel = body["error"]["message"].asString().map { [$0] } ?? []
        return topLevel + fieldErrorMessages(in: body["fieldErrors"])
    }

    private static func fieldErrorMessages(in fieldErrors: BTJSON) -> [String] {
        (fieldErrors.asArray() ?? []).flatMap { fieldError in
            (fieldError["message"].asString().map { [$0] } ?? []) + fieldErrorMessages(in: fieldError["fieldErrors"])
        }
    }

    private func validateClientToken() throws {
        guard apiClient.authorization.type == .clientToken else {
            throw PayPalSavedPaymentMethodError.invalidAuthorization
        }
    }

    private func paymentMethodIDJWT() throws -> String {
        try validateClientToken()

        guard let jwt = (apiClient.authorization as? ClientTokenAuthorizationProviding)?.paymentMethodIDJWT else {
            throw PayPalSavedPaymentMethodError.missingPaymentMethodIDJWT
        }
        return jwt
    }
}
