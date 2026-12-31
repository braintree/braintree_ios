import Testing
import Foundation
@testable import BraintreeCore
@testable import BraintreeSEPADirectDebit
@testable import BraintreeTestShared

@Suite("BTSEPADirectDebitClient")
struct BTSEPADirectDebitClient_Tests {

    let authorization = "sandbox_9dbg82cq_dcpspy2brwdjr3qn"
    let mockAPIClient: MockSEPAAPIClient
    let mockWebAuthenticationSession = MockWebAuthenticationSession()
    let sepaDirectDebitClient: BTSEPADirectDebitClient
    let sepaDirectDebitRequest = BTSEPADirectDebitRequest(
        accountHolderName: "John Doe",
        iban: "FR891751244434203564412313",
        customerID: "A0E243A0A200491D929D",
        billingAddress: BTPostalAddress(
            streetAddress: "Kantstraße 70",
            extendedAddress: "#170",
            locality: "Freistaat Sachsen",
            countryCodeAlpha2: "FR",
            postalCode: "09456",
            region: "Annaberg-buchholz"
        ),
        merchantAccountID: "eur_pwpp_multi_account_merchant_account"
    )

    init() {
        mockAPIClient = MockSEPAAPIClient(authorization: authorization)
        sepaDirectDebitClient = BTSEPADirectDebitClient(
            authorization: authorization,
            webAuthenticationSession: mockWebAuthenticationSession,
            sepaDirectDebitAPI: SEPADirectDebitAPI(apiClient: mockAPIClient)
        )
        sepaDirectDebitClient.apiClient = mockAPIClient
    }

    // MARK: - Create Mandate

    @Test("tokenize throws and sends analytics when create mandate fails")
    func tokenize_createMandateFails_throwsErrorAndSendsAnalytics() async {
        mockAPIClient.cannedResponseError = NSError(
            domain: "CannedError",
            code: 0,
            userInfo: [NSLocalizedDescriptionKey: "This is a create mandate fake error"]
        )

        let error = await #expect(throws: NSError.self) {
            try await sepaDirectDebitClient.tokenize(sepaDirectDebitRequest)
        }

        #expect(error?.domain == "CannedError")
        #expect(error?.code == 0)
        #expect(error?.localizedDescription == "This is a create mandate fake error")
        #expect(mockAPIClient.postedAnalyticsEvents.suffix(2) == [
            BTSEPADirectAnalytics.createMandateFailed,
            BTSEPADirectAnalytics.tokenizeFailed
        ])
    }

    @Test("tokenize throws noBodyReturned when create mandate returns no body")
    func tokenize_createMandateReturnsNoBody_throwsErrorAndSendsAnalytics() async {
        mockAPIClient.cannedResponseBody = nil

        await #expect(throws: BTSEPADirectDebitError.noBodyReturned) {
            try await sepaDirectDebitClient.tokenize(sepaDirectDebitRequest)
        }

        #expect(mockAPIClient.postedAnalyticsEvents.suffix(2) == [
            BTSEPADirectAnalytics.createMandateFailed,
            BTSEPADirectAnalytics.tokenizeFailed
        ])
    }

    @Test("tokenize throws approvalURLInvalid when the approval URL can't be parsed")
    func tokenize_createMandateReturnsInvalidApprovalURL_throwsErrorAndSendsAnalytics() async {
        // An empty string, not whitespace: since iOS 17, `URL(string:)` percent-encodes whitespace instead of returning nil.
        mockAPIClient.cannedResponseBody = Self.createMandateResponse(approvalURL: "")

        await #expect(throws: BTSEPADirectDebitError.approvalURLInvalid) {
            try await sepaDirectDebitClient.tokenize(sepaDirectDebitRequest)
        }

        #expect(mockAPIClient.postedAnalyticsEvents.suffix(2) == [
            BTSEPADirectAnalytics.createMandateFailed,
            BTSEPADirectAnalytics.tokenizeFailed
        ])
        #expect(!mockAPIClient.postedAnalyticsEvents.contains(BTSEPADirectAnalytics.challengePresentationSucceeded))
    }

    // MARK: - Already Approved Mandate

    @Test("tokenize skips the web flow and returns a nonce when the mandate is already approved")
    func tokenize_alreadyApprovedMandate_returnsNonceAndSendsAnalytics() async throws {
        mockAPIClient.cannedPOSTResponses = [
            Self.createMandatePath: .success(Self.createMandateResponse(approvalURL: "null")),
            Self.tokenizePath: .success(Self.tokenizeResponse)
        ]

        let nonce = try await sepaDirectDebitClient.tokenize(sepaDirectDebitRequest)

        #expect(nonce.nonce == "a-fake-payment-method-nonce")
        #expect(nonce.ibanLastFour == "1234")
        #expect(nonce.customerID == "a-customer-id")
        #expect(nonce.mandateType == .recurrent)
        #expect(!mockAPIClient.postedAnalyticsEvents.contains(BTSEPADirectAnalytics.challengePresentationSucceeded))
        #expect(mockAPIClient.postedAnalyticsEvents.suffix(2) == [
            BTSEPADirectAnalytics.createMandateSucceeded,
            BTSEPADirectAnalytics.tokenizeSucceeded
        ])
    }

    @Test("tokenize throws and sends analytics when tokenizing an already approved mandate fails")
    func tokenize_alreadyApprovedMandate_tokenizeFails_throwsErrorAndSendsAnalytics() async {
        mockAPIClient.cannedPOSTResponses = [
            Self.createMandatePath: .success(Self.createMandateResponse(approvalURL: "null")),
            Self.tokenizePath: .failure(Self.tokenizeError)
        ]

        let error = await #expect(throws: NSError.self) {
            try await sepaDirectDebitClient.tokenize(sepaDirectDebitRequest)
        }

        #expect(error?.domain == "CannedError")
        #expect(error?.localizedDescription == "This is a fake tokenize request error")
        #expect(mockAPIClient.postedAnalyticsEvents.contains(BTSEPADirectAnalytics.createMandateSucceeded))
        #expect(mockAPIClient.postedAnalyticsEvents.last == BTSEPADirectAnalytics.tokenizeFailed)
    }

    // MARK: - Web Authentication Flow

    @Test("tokenize presents the mandate, then returns a nonce when the user approves it")
    func tokenize_webFlowSucceeds_returnsNonceAndSendsAnalytics() async throws {
        mockAPIClient.cannedPOSTResponses = [
            Self.createMandatePath: .success(Self.createMandateResponse(approvalURL: "https://example-success")),
            Self.tokenizePath: .success(Self.tokenizeResponse)
        ]
        mockWebAuthenticationSession.cannedResponseURL = URL(string: "https://example/sepa/success?success=true")

        let nonce = try await sepaDirectDebitClient.tokenize(sepaDirectDebitRequest)

        #expect(nonce.nonce == "a-fake-payment-method-nonce")
        #expect(nonce.ibanLastFour == "1234")
        #expect(nonce.customerID == "a-customer-id")
        #expect(nonce.mandateType == .recurrent)
        #expect(mockAPIClient.postedAnalyticsEvents.suffix(4) == [
            BTSEPADirectAnalytics.challengePresentationSucceeded,
            BTSEPADirectAnalytics.challengeSucceeded,
            BTSEPADirectAnalytics.createMandateSucceeded,
            BTSEPADirectAnalytics.tokenizeSucceeded
        ])
    }

    @Test("tokenize throws and sends analytics when tokenizing fails after the user approves the mandate")
    func tokenize_webFlowSucceeds_tokenizeFails_throwsErrorAndSendsAnalytics() async {
        mockAPIClient.cannedPOSTResponses = [
            Self.createMandatePath: .success(Self.createMandateResponse(approvalURL: "https://example-success")),
            Self.tokenizePath: .failure(Self.tokenizeError)
        ]
        mockWebAuthenticationSession.cannedResponseURL = URL(string: "https://example/sepa/success?success=true")

        let error = await #expect(throws: NSError.self) {
            try await sepaDirectDebitClient.tokenize(sepaDirectDebitRequest)
        }

        #expect(error?.domain == "CannedError")
        #expect(error?.localizedDescription == "This is a fake tokenize request error")
        #expect(mockAPIClient.postedAnalyticsEvents.contains(BTSEPADirectAnalytics.challengeSucceeded))
        #expect(mockAPIClient.postedAnalyticsEvents.last == BTSEPADirectAnalytics.tokenizeFailed)
    }

    @Test("tokenize throws webFlowCanceled when the user cancels the web flow")
    func tokenize_webFlowCanceled_throwsErrorAndSendsAnalytics() async {
        mockAPIClient.cannedResponseBody = Self.createMandateResponse(approvalURL: "https://example-success")
        mockWebAuthenticationSession.cannedErrorResponse = BTSEPADirectDebitError.webFlowCanceled as NSError

        await #expect(throws: BTSEPADirectDebitError.webFlowCanceled) {
            try await sepaDirectDebitClient.tokenize(sepaDirectDebitRequest)
        }

        #expect(mockAPIClient.postedAnalyticsEvents.contains(BTSEPADirectAnalytics.challengeCanceled))
        #expect(mockAPIClient.postedAnalyticsEvents.last == BTSEPADirectAnalytics.tokenizeFailed)
    }

    @Test("tokenize throws resultURLInvalid when the web flow returns an unexpected URL")
    func tokenize_webFlowReturnsInvalidURL_throwsErrorAndSendsAnalytics() async {
        mockAPIClient.cannedResponseBody = Self.createMandateResponse(approvalURL: "https://example-success")
        mockWebAuthenticationSession.cannedResponseURL = URL(string: "invalid-url")

        await #expect(throws: BTSEPADirectDebitError.resultURLInvalid) {
            try await sepaDirectDebitClient.tokenize(sepaDirectDebitRequest)
        }

        #expect(mockAPIClient.postedAnalyticsEvents.contains(BTSEPADirectAnalytics.challengeFailed))
        #expect(mockAPIClient.postedAnalyticsEvents.last == BTSEPADirectAnalytics.tokenizeFailed)
    }

    // MARK: - Completion Handler

    @Test(
        "tokenize completion is invoked on the main thread",
        .timeLimit(.minutes(1)),
        arguments: CompletionOutcome.allCases
    )
    func tokenize_completionInvokedOnMainThread(outcome: CompletionOutcome) async {
        switch outcome {
        case .success:
            mockAPIClient.cannedPOSTResponses = [
                Self.createMandatePath: .success(Self.createMandateResponse(approvalURL: "null")),
                Self.tokenizePath: .success(Self.tokenizeResponse)
            ]
        case .failure:
            mockAPIClient.cannedResponseError = NSError(domain: "com.example.error", code: 1, userInfo: nil)
        }

        let isMainThread = await withCheckedContinuation { continuation in
            sepaDirectDebitClient.tokenize(sepaDirectDebitRequest) { _, _ in
                continuation.resume(returning: Thread.isMainThread)
            }
        }

        #expect(isMainThread)
    }

    enum CompletionOutcome: CaseIterable {
        case success
        case failure
    }

    // MARK: - Fixtures

    private static let createMandatePath = "v1/sepa_debit"
    private static let tokenizePath = "v1/payment_methods/sepa_debit_accounts"

    private static let tokenizeResponse = BTJSON(
        value: [
            "nonce": "a-fake-payment-method-nonce",
            "details": [
                "ibanLastChars": "1234",
                "merchantOrPartnerCustomerId": "a-customer-id",
                "mandateType": "RECURRENT"
            ]
        ] as [String: Any]
    )

    private static let tokenizeError = NSError(
        domain: "CannedError",
        code: 0,
        userInfo: [NSLocalizedDescriptionKey: "This is a fake tokenize request error"]
    )

    private static func createMandateResponse(approvalURL: String) -> BTJSON {
        BTJSON(
            value: [
                "message": [
                    "body": [
                        "sepaDebitAccount": [
                            "approvalUrl": approvalURL,
                            "last4": "1234",
                            "merchantOrPartnerCustomerId": "a-customer-id",
                            "bankReferenceToken": "a-bank-reference-token",
                            "mandateType": "ONE_OFF"
                        ]
                    ]
                ]
            ]
        )
    }
}

/// A `MockAPIClient` that can return a different response for each POST path.
///
/// `BTSEPADirectDebitClient.tokenize` makes two POSTs (create mandate, then tokenize). `MockAPIClient` returns
/// the same canned body for both, so it can't drive the web-flow success path. Paths not in `cannedPOSTResponses`
/// fall back to `MockAPIClient`'s canned response.
final class MockSEPAAPIClient: MockAPIClient {

    var cannedPOSTResponses: [String: Result<BTJSON?, NSError>] = [:]

    override func post(
        _ path: String,
        parameters: Encodable? = nil,
        headers: [String: String]? = nil,
        httpType: BTAPIClientHTTPService = .gateway
    ) async throws -> (BTJSON?, HTTPURLResponse?) {
        guard let response = cannedPOSTResponses[path] else {
            return try await super.post(path, parameters: parameters, headers: headers, httpType: httpType)
        }

        return (try response.get(), nil)
    }
}
