import Testing
import Foundation
@testable import BraintreeCore
@testable import BraintreeCard
@testable import BraintreeTestShared

@Suite("BTCardClient")
struct BTCardClient_Tests {

    // MARK: - Properties

    private static let authorization = "development_tokenization_key"
    private static let customerInputValidationErrorKey = "BTCustomerInputBraintreeValidationErrorsKey"

    let mockAPIClient: MockAPIClient
    let cardClient: BTCardClient

    // MARK: - Initializer

    init() {
        mockAPIClient = MockAPIClient(authorization: Self.authorization)
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [] as [Any?])

        cardClient = BTCardClient(authorization: Self.authorization)
        cardClient.apiClient = mockAPIClient
    }

    // MARK: - Helpers

    private static func makeCard() -> BTCard {
        BTCard(
            number: "4111111111111111",
            expirationMonth: "12",
            expirationYear: "2038",
            cvv: "1234"
        )
    }

    /// Configures the mock API client so the card client tokenizes through the GraphQL API.
    private func enableGraphQL(features: [String] = ["tokenize_credit_cards"]) {
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [
            "graphQL": [
                "url": "graphql://graphql",
                "features": features
            ] as [String: Any]
        ])
    }

    private static let binDataJSON: [String: Any] = [
        "prepaid": "Yes",
        "healthcare": "Yes",
        "debit": "No",
        "durbinRegulated": "No",
        "commercial": "Yes",
        "payroll": "No",
        "issuingBank": "US",
        "countryOfIssuance": "Something",
        "productId": "123"
    ]

    private static func restSuccessResponse() -> BTJSON {
        BTJSON(value: [
            "creditCards": [
                [
                    "nonce": "fake-nonce",
                    "details": [
                        "lastTwo": "11",
                        "cardType": "visa"
                    ]
                ] as [String: Any]
            ]
        ])
    }

    private static func graphQLSuccessResponse() -> BTJSON {
        BTJSON(value: [
            "data": [
                "tokenizeCreditCard": [
                    "token": "a-nonce",
                    "creditCard": [
                        "brand": "Visa",
                        "last4": "1111",
                        "binData": binDataJSON
                    ] as [String: Any]
                ] as [String: Any]
            ],
            "extensions": [] as [Any?]
        ] as [String: Any])
    }

    private static func fieldValidationResponse(code: String, message: String) -> BTJSON {
        BTJSON(value: [
            "error": [
                "message": "Credit card is invalid"
            ],
            "fieldErrors": [
                [
                    "field": "creditCard",
                    "fieldErrors": [
                        [
                            "field": "number",
                            "message": message,
                            "code": code
                        ]
                    ]
                ] as [String: Any]
            ]
        ] as [String: Any])
    }

    private static func unprocessableEntityError(responseBody: BTJSON) -> NSError {
        NSError(
            domain: BTHTTPError.errorDomain,
            code: BTHTTPError.clientError([:]).errorCode,
            userInfo: [
                BTCoreConstants.urlResponseKey: HTTPURLResponse(
                    url: URL(string: "http://fake")!,
                    statusCode: 422,
                    httpVersion: nil,
                    headerFields: nil
                )!,
                BTCoreConstants.jsonResponseBodyKey: responseBody
            ]
        )
    }

    private static func validationErrorJSON(from error: NSError) -> NSDictionary? {
        (error.userInfo as NSDictionary)[customerInputValidationErrorKey] as? NSDictionary
    }

    /// Wraps the completion-handler variant of `tokenize` so tests can assert on its result.
    private func tokenizeWithCompletion(_ card: BTCard) async -> (nonce: BTCardNonce?, error: Error?) {
        await withCheckedContinuation { continuation in
            cardClient.tokenize(card) { nonce, error in
                continuation.resume(returning: (nonce, error))
            }
        }
    }

    // MARK: - tokenize (REST API)

    @Test("tokenize posts the card data to the gateway API with authentication insight")
    func tokenize_postsCardDataToClientAPI() async throws {
        let card = BTCard(
            number: "4111111111111111",
            expirationMonth: "12",
            expirationYear: "2038",
            cvv: "1234",
            cardholderName: "Brian Tree",
            authenticationInsightRequested: true,
            merchantAccountID: "some merchant account id"
        )

        _ = try await cardClient.tokenize(card)

        #expect(mockAPIClient.lastPOSTPath == "v1/payment_methods/credit_cards")
        #expect(mockAPIClient.lastPOSTAPIClientHTTPType == .gateway)

        let params = try #require(mockAPIClient.lastPOSTParameters)
        #expect(params["authenticationInsight"] as? Bool == true)
        #expect(params["merchantAccountId"] as? String == "some merchant account id")

        let cardParams = try #require(params["credit_card"] as? [String: Any])
        #expect(cardParams["number"] as? String == "4111111111111111")
        #expect(cardParams["expiration_month"] as? String == "12")
        #expect(cardParams["expiration_year"] as? String == "2038")
        #expect(cardParams["cvv"] as? String == "1234")
        #expect(cardParams["cardholder_name"] as? String == "Brian Tree")
    }

    @Test("tokenize omits authentication insight when it is not requested")
    func tokenize_whenAuthInsightIsNotRequested_postsCardDataWithoutAuthInsight() async throws {
        let card = BTCard(
            number: "4111111111111111",
            expirationMonth: "12",
            expirationYear: "2038",
            cvv: "1234",
            cardholderName: "Brian Tree",
            authenticationInsightRequested: false
        )

        _ = try await cardClient.tokenize(card)

        #expect(mockAPIClient.lastPOSTPath == "v1/payment_methods/credit_cards")
        #expect(mockAPIClient.lastPOSTAPIClientHTTPType == .gateway)

        let params = try #require(mockAPIClient.lastPOSTParameters)
        #expect(params["authenticationInsight"] == nil)
        #expect(params["merchantAccountId"] == nil)
    }

    @Test("tokenize returns a nonce when the API client succeeds")
    func tokenize_whenAPIClientSucceeds_returnsTokenizedCard() async throws {
        mockAPIClient.cannedResponseBody = Self.restSuccessResponse()

        let tokenizedCard = try await cardClient.tokenize(Self.makeCard())

        #expect(tokenizedCard.nonce == "fake-nonce")
        #expect(tokenizedCard.lastTwo == "11")
        #expect(tokenizedCard.cardNetwork == .visa)
    }

    @Test("tokenize throws the API client's error when the request fails")
    func tokenize_whenAPIClientFails_throwsError() async {
        let mockError = NSError(domain: "TestErrorDomain", code: 1, userInfo: nil)
        mockAPIClient.cannedResponseError = mockError

        let error = await #expect(throws: NSError.self) {
            try await cardClient.tokenize(Self.makeCard())
        }

        #expect(error == mockError)
    }

    @Test(
        "tokenize maps a 422 response to a card error",
        arguments: [
            (code: "81716", message: "Credit card number must be 12-19 digits", errorCode: BTCardError.customerInputInvalid([:]).errorCode),
            (code: "81724", message: "Duplicate card exists in the vault.", errorCode: BTCardError.cardAlreadyExists([:]).errorCode)
        ]
    )
    func tokenize_whenTokenizationEndpointReturns422_throwsValidationError(
        code: String,
        message: String,
        errorCode: Int
    ) async throws {
        let responseBody = Self.fieldValidationResponse(code: code, message: message)
        mockAPIClient.cannedResponseError = Self.unprocessableEntityError(responseBody: responseBody)

        let error = try #require(await #expect(throws: NSError.self) {
            try await cardClient.tokenize(Self.makeCard())
        })

        #expect(error.domain == BTCardError.errorDomain)
        #expect(error.code == errorCode)
        #expect(Self.validationErrorJSON(from: error) == responseBody.asDictionary() as NSDictionary?)
        #expect(error.localizedDescription == "Credit card is invalid")
        #expect(error.localizedFailureReason == message)
    }

    @Test("tokenize passes through errors that are not 422 responses")
    func tokenize_whenTokenizationEndpointReturnsAnyNon422Error_throwsOriginalError() async {
        mockAPIClient.cannedResponseError = NSError(
            domain: BTHTTPError.errorDomain,
            code: BTHTTPError.clientError([:]).errorCode,
            userInfo: nil
        )

        let error = await #expect(throws: NSError.self) {
            try await cardClient.tokenize(Self.makeCard())
        }

        #expect(error?.domain == BTHTTPError.errorDomain)
        #expect(error?.code == BTHTTPError.clientError([:]).errorCode)
    }

    @Test("tokenize posts the _meta parameters to the server")
    func tokenize_whenSuccessful_postsMetaParameter() async throws {
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [:] as [String?: Any])

        _ = try await cardClient.tokenize(Self.makeCard())

        #expect(mockAPIClient.lastPOSTPath == "v1/payment_methods/credit_cards")

        let lastPOSTParameters = try #require(mockAPIClient.lastPOSTParameters)
        let metaParameters = try #require(lastPOSTParameters["_meta"] as? [String: Any])
        #expect(metaParameters["source"] as? String == "unknown")
        #expect(metaParameters["integration"] as? String == "custom")
        #expect(metaParameters["sessionId"] as? String == mockAPIClient.metadata.sessionID)
    }

    // MARK: - tokenize (GraphQL API)

    @Test("tokenize throws an integration error when authentication insight is requested without a merchant account ID")
    func tokenize_whenAuthInsightRequested_andMerchantAccountIDIsNil_throwsError() async {
        enableGraphQL()
        let card = BTCard(
            number: "4111111111111111",
            expirationMonth: "12",
            expirationYear: "2038",
            cvv: "1234",
            authenticationInsightRequested: true,
            merchantAccountID: nil
        )

        let error = await #expect(throws: BTCardError.self) {
            try await cardClient.tokenize(card)
        }

        #expect(error?.localizedDescription == "BTCardClient tokenization failed because a merchant account ID is required when authenticationInsightRequested is true.")
    }

    @Test("tokenize posts the card data to the GraphQL API when GraphQL tokenization is enabled")
    func tokenize_whenGraphQLIsEnabled_postsCardDataToGraphQLAPI() async throws {
        enableGraphQL()
        let card = BTCard(
            number: "4111111111111111",
            expirationMonth: "12",
            expirationYear: "2038",
            cvv: "1234",
            cardholderName: "Brian Tree"
        )

        _ = try await cardClient.tokenize(card)

        #expect(mockAPIClient.lastPOSTAPIClientHTTPType == .graphQLAPI)

        var lastPOSTParameters = try #require(mockAPIClient.lastPOSTParameters)
        lastPOSTParameters.removeValue(forKey: "clientSdkMetadata")

        let expected = try card.graphQLParameters().toDictionary()
        #expect(lastPOSTParameters as NSDictionary == expected as NSDictionary)
    }

    @Test("tokenize posts the card data to the gateway API when GraphQL is not configured")
    func tokenize_whenGraphQLIsDisabled_postsCardDataToGatewayAPI() async throws {
        let card = BTCard(
            number: "4111111111111111",
            expirationMonth: "12",
            expirationYear: "2038",
            cvv: "1234",
            cardholderName: "Brian Tree"
        )

        _ = try await cardClient.tokenize(card)

        #expect(mockAPIClient.lastPOSTAPIClientHTTPType == .gateway)

        var lastPOSTParameters = try #require(mockAPIClient.lastPOSTParameters)
        lastPOSTParameters.removeValue(forKey: "clientSdkMetadata")

        let expected = try card.parameters(apiClient: mockAPIClient).toDictionary()
        #expect(lastPOSTParameters as NSDictionary == expected as NSDictionary)
    }

    @Test("tokenize posts the card data to the gateway API when the GraphQL tokenization feature is not enabled")
    func tokenize_whenGraphQLFeatureIsNotEnabled_postsCardDataToGatewayAPI() async throws {
        enableGraphQL(features: ["do_not_tokenize_credit_cards"])

        _ = try await cardClient.tokenize(Self.makeCard())

        #expect(mockAPIClient.lastPOSTAPIClientHTTPType == .gateway)
    }

    @Test("tokenize returns a nonce when GraphQL tokenization succeeds")
    func tokenize_whenGraphQLIsEnabledAndTokenizationIsSuccessful_returnsACardNonce() async throws {
        enableGraphQL()
        mockAPIClient.cannedResponseBody = Self.graphQLSuccessResponse()

        let tokenizedCard = try await cardClient.tokenize(Self.makeCard())

        #expect(tokenizedCard.nonce == "a-nonce")
        #expect(tokenizedCard.type == "Visa")
        #expect(tokenizedCard.lastTwo == "11")
        #expect(tokenizedCard.cardNetwork == .visa)
        #expect(tokenizedCard.binData.prepaid == "Yes")
        #expect(tokenizedCard.binData.healthcare == "Yes")
        #expect(tokenizedCard.binData.debit == "No")
        #expect(tokenizedCard.binData.durbinRegulated == "No")
        #expect(tokenizedCard.binData.commercial == "Yes")
        #expect(tokenizedCard.binData.payroll == "No")
        #expect(tokenizedCard.binData.issuingBank == "US")
        #expect(tokenizedCard.binData.countryOfIssuance == "Something")
        #expect(tokenizedCard.binData.productID == "123")
    }

    @Test("tokenize maps a GraphQL 422 duplicate card response to a card error")
    func tokenize_whenGraphQLTokenizationEndpointReturns422AndCode81724_throwsCardAlreadyExistsError() async throws {
        enableGraphQL()
        let responseBody = BTJSON(value: [
            "errors": [
                [
                    "message": "Duplicate card exists in the vault",
                    "locations": [["line": 2, "column": 3]],
                    "path": ["tokenizeCreditCard"],
                    "extensions": [
                        "errorClass": "VALIDATION",
                        "errorType": "user_error",
                        "inputPath": ["input", "creditCard", "number"],
                        "legacyCode": "81724"
                    ] as [String: Any]
                ] as [String: Any]
            ],
            "data": [
                "tokenizeCreditCard": "null"
            ],
            "extensions": [
                "requestId": "3521c97e-a420-47f4-a8ef-a8cefb0fa635"
            ]
        ] as [String: Any])
        mockAPIClient.cannedResponseError = Self.unprocessableEntityError(responseBody: responseBody)

        let error = try #require(await #expect(throws: NSError.self) {
            try await cardClient.tokenize(Self.makeCard())
        })

        #expect(error.domain == BTCardError.errorDomain)
        #expect(error.code == BTCardError.cardAlreadyExists([:]).errorCode)
        #expect(Self.validationErrorJSON(from: error) == responseBody.asDictionary() as NSDictionary?)
    }

    // MARK: - tokenize (analytics)

    @Test("tokenize sends a succeeded analytics event", arguments: [false, true])
    func tokenize_whenSuccessful_sendsSucceededAnalyticsEvent(usesGraphQL: Bool) async throws {
        if usesGraphQL {
            enableGraphQL()
            mockAPIClient.cannedResponseBody = Self.graphQLSuccessResponse()
        }

        _ = try await cardClient.tokenize(Self.makeCard())

        #expect(mockAPIClient.postedAnalyticsEvents.suffix(2) == ["card:tokenize:started", "card:tokenize:succeeded"])
    }

    @Test("tokenize sends a failed analytics event", arguments: [false, true])
    func tokenize_whenFails_sendsFailedAnalyticsEvent(usesGraphQL: Bool) async {
        if usesGraphQL {
            enableGraphQL()
        }
        let responseBody = Self.fieldValidationResponse(code: "81716", message: "Credit card number must be 12-19 digits")
        mockAPIClient.cannedResponseError = Self.unprocessableEntityError(responseBody: responseBody)

        _ = try? await cardClient.tokenize(Self.makeCard())

        #expect(mockAPIClient.postedAnalyticsEvents.first == "card:tokenize:started")
        #expect(mockAPIClient.postedAnalyticsEvents.contains("card:tokenize:failed"))
    }

    // MARK: - tokenize (completion handler)

    @Test("tokenize(completion:) returns a nonce when the API client succeeds")
    func tokenizeWithCompletion_whenAPIClientSucceeds_returnsTokenizedCard() async throws {
        mockAPIClient.cannedResponseBody = Self.restSuccessResponse()

        let result = await tokenizeWithCompletion(Self.makeCard())

        #expect(result.error == nil)
        let tokenizedCard = try #require(result.nonce)
        #expect(tokenizedCard.nonce == "fake-nonce")
        #expect(tokenizedCard.lastTwo == "11")
        #expect(tokenizedCard.cardNetwork == .visa)
    }

    @Test("tokenize(completion:) returns the API client's error when the request fails")
    func tokenizeWithCompletion_whenAPIClientFails_returnsError() async {
        let mockError = NSError(domain: "TestErrorDomain", code: 1, userInfo: nil)
        mockAPIClient.cannedResponseError = mockError

        let result = await tokenizeWithCompletion(Self.makeCard())

        #expect(result.nonce == nil)
        #expect(result.error as NSError? == mockError)
    }

    @Test("tokenize(completion:) returns a card error for a 422 response")
    func tokenizeWithCompletion_whenTokenizationEndpointReturns422_returnsValidationError() async throws {
        let responseBody = Self.fieldValidationResponse(code: "81716", message: "Credit card number must be 12-19 digits")
        mockAPIClient.cannedResponseError = Self.unprocessableEntityError(responseBody: responseBody)

        let result = await tokenizeWithCompletion(Self.makeCard())

        #expect(result.nonce == nil)
        let error = try #require(result.error as NSError?)
        #expect(error.domain == BTCardError.errorDomain)
        #expect(error.code == BTCardError.customerInputInvalid([:]).errorCode)
    }
}
