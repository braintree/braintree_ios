import Foundation
import BraintreePaymentActions

/// Talks to the real SDK and the sample merchant server.
@MainActor
class LivePaymentActionsFlowService: PaymentActionsFlowService {

    private var client: BTPaymentActionsClient?

    /// The client token the active `BTPaymentActionsClient` was created with.
    private(set) var clientToken: String?

    func createPaymentAction(options: PaymentActionOptions) async throws -> String {
        let credentials = try await fetchCredentials(options: options)

        let launchOptions = BTPaymentActionThreeDSecureOptions()
        launchOptions.requestorAppURL = URL(string: "com.braintreepayments.Demo.payments://")
        client = BTPaymentActionsClient(
            authorization: credentials.clientToken,
            threeDSecureLaunchOptions: launchOptions
        )
        clientToken = credentials.clientToken
        return credentials.paymentActionID
    }

    /// Where the client token and Payment Action ID come from. Overridden by the hybrid backend.
    func fetchCredentials(options: PaymentActionOptions) async throws -> (clientToken: String, paymentActionID: String) {
        let response: BraintreeDemoMerchantAPIClient.PaymentActionResponse = try await withCheckedThrowingContinuation { continuation in
            BraintreeDemoMerchantAPIClient.shared.fetchPaymentActionClientToken(
                amount: "10.00",
                merchantAccountID: BraintreeDemoSettings.sandboxMerchantAccountID,
                confirmationMethod: options.confirmation.rawValue,
                captureMethod: options.capture.rawValue
            ) { response, error in
                if let response {
                    continuation.resume(returning: response)
                } else {
                    continuation.resume(throwing: error ?? PaymentActionsDemoError.clientTokenUnavailable)
                }
            }
        }
        return (response.clientToken, response.paymentAction.id)
    }

    func submit(card: BTCreditCard) async throws -> PaymentOutcome {
        guard let client else { throw PaymentActionsDemoError.noActivePaymentAction }
        return PaymentOutcome(try await client.submitForPaymentAction(card))
    }

    func confirm(paymentActionID: String) async throws -> PaymentOutcome? {
        let confirmed: BraintreeDemoMerchantAPIClient.PaymentActionDetail = try await withCheckedThrowingContinuation { continuation in
            BraintreeDemoMerchantAPIClient.shared.confirmPaymentAction(paymentActionID: paymentActionID) { detail, error in
                if let detail {
                    continuation.resume(returning: detail)
                } else {
                    continuation.resume(throwing: error ?? PaymentActionsDemoError.unexpectedState)
                }
            }
        }
        return PaymentOutcome(status: PaymentOutcome.Status(serverStatus: confirmed.status), paymentActionID: confirmed.id)
    }

    func handleNextAction() async throws -> PaymentOutcome {
        guard let client else { throw PaymentActionsDemoError.noActivePaymentAction }
        return PaymentOutcome(try await client.handleNextAction())
    }
}

private extension PaymentOutcome {

    init(_ result: BTPaymentActionResult) {
        self.init(status: Status(result), paymentActionID: result.id)
    }
}

private extension PaymentOutcome.Status {

    /// Maps the status string the merchant server's confirm route returns.
    init(serverStatus: String) {
        switch serverStatus.uppercased() {
        case "SUCCEEDED": self = .success
        case "REQUIRES_CAPTURE": self = .capturePending
        case "READY_FOR_CONFIRMATION": self = .confirmationRequired
        case "REQUIRES_PAYMENT_METHOD": self = .declined
        case "REQUIRES_CUSTOMER_ACTION": self = .customerActionRequired
        case "PROCESSING": self = .processing
        case "CANCELED", "CANCELLED": self = .canceled
        case "EXPIRED": self = .expired
        default: self = .unrecognized
        }
    }

    init(_ result: BTPaymentActionResult) {
        switch result.type {
        case .completed:
            self = .success
        case .serverActionRequired:
            let serverAction = (result as? BTServerActionRequiredResult)?.serverAction
            self = serverAction == .capture ? .capturePending : .confirmationRequired
        case .paymentMethodRequired:
            self = .declined
        case .customerActionRequired:
            self = .customerActionRequired
        case .threeDSecureCanceled:
            self = .threeDSecureCanceled
        case .canceled:
            self = .canceled
        case .expired:
            self = .expired
        case .processing:
            self = .processing
        case .unrecognized:
            self = .unrecognized
        @unknown default:
            self = .unrecognized
        }
    }
}
