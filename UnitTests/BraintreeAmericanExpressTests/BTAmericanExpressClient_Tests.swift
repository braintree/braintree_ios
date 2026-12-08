import Testing
import Foundation
import BraintreeCore
@testable import BraintreeTestShared
@testable import BraintreeAmericanExpress

@Suite("BTAmericanExpressClient")
struct BTAmericanExpressClient_Tests {

    let mockAPIClient = MockAPIClient(authorization: "development_client_key")
    let amexClient: BTAmericanExpressClient

    private static let successResponse: [String: Any] = [
        "conversionRate": "0.0070",
        "currencyAmount": "316795.03",
        "currencyIsoCode": "USD",
        "requestId": "715f4712-8690-49ed-8cc5-d7fb1c2d",
        "rewardsAmount": "45256433",
        "rewardsUnit": "Points"
    ]

    init() {
        amexClient = BTAmericanExpressClient(authorization: "development_tokenization_key")
        amexClient.apiClient = mockAPIClient
    }

    @Test("getRewardsBalance formats the GET request")
    func getRewardsBalance_formatsGETRequest() async throws {
        _ = try? await amexClient.getRewardsBalance(forNonce: "fake-nonce", currencyISOCode: "fake-code")

        #expect(mockAPIClient.lastGETPath == "v1/payment_methods/amex_rewards_balance")

        let lastGETParameters = try #require(mockAPIClient.lastGETParameters)
        #expect(lastGETParameters["currencyIsoCode"] as? String == "fake-code")
        #expect(lastGETParameters["paymentMethodNonce"] as? String == "fake-nonce")
    }

    @Test("getRewardsBalance sends started and succeeded analytics on success")
    func getRewardsBalance_sendsAnalyticsEventOnSuccess() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: Self.successResponse)

        let rewardsBalance = try await amexClient.getRewardsBalance(forNonce: "fake-nonce", currencyISOCode: "USD")

        #expect(rewardsBalance.rewardsAmount == "45256433")
        #expect(mockAPIClient.postedAnalyticsEvents.suffix(2) == ["amex:rewards-balance:started", "amex:rewards-balance:succeeded"])
    }

    @Test("getRewardsBalance sends started and failed analytics on error")
    func getRewardsBalance_sendsAnalyticsEventOnError() async {
        mockAPIClient.cannedResponseError = NSError(
            domain: "foo",
            code: 100,
            userInfo: [NSLocalizedDescriptionKey: "Fake description"]
        )

        let error = await #expect(throws: NSError.self) {
            try await amexClient.getRewardsBalance(forNonce: "fake-nonce", currencyISOCode: "USD")
        }

        #expect(error?.code == 100)
        #expect(error?.localizedDescription == "Fake description")
        #expect(error?.domain == "foo")
        #expect(mockAPIClient.postedAnalyticsEvents.suffix(2) == ["amex:rewards-balance:started", "amex:rewards-balance:failed"])
    }

    @Test("getRewardsBalance sends failed analytics when the API response is nil")
    func getRewardsBalance_sendsAnalyticsEventOnNilAPIResponse() async {
        mockAPIClient.cannedResponseBody = nil

        let error = await #expect(throws: NSError.self) {
            try await amexClient.getRewardsBalance(forNonce: "fake-nonce", currencyISOCode: "USD")
        }

        #expect(error?.code == BTAmericanExpressError.noRewardsData.errorCode)
        #expect(error?.localizedDescription == "No American Express Rewards data was returned. Please contact support.")
        #expect(error?.domain == BTAmericanExpressError.errorDomain)
        #expect(mockAPIClient.postedAnalyticsEvents.suffix(2) == ["amex:rewards-balance:started", "amex:rewards-balance:failed"])
    }

    @Test("getRewardsBalance returns an error for invalid authorization")
    func getRewardsBalance_withInvalidAuthorization_returnsError() async {
        // Intentionally not injecting the mock: an invalid authorization string must fail before any request.
        let badAuthClient = BTAmericanExpressClient(authorization: "badAuth")

        let error = await #expect(throws: NSError.self) {
            try await badAuthClient.getRewardsBalance(forNonce: "", currencyISOCode: "")
        }

        #expect(error?.code == BTAPIClientError.invalidAuthorization("").errorCode)
        #expect(error?.localizedDescription == "Invalid authorization provided: badAuth. See https://developer.paypal.com/braintree/docs/guides/client-sdk/setup/ios/v6#initialization for more info.")
        #expect(error?.domain == BTAPIClientError.errorDomain)
    }

    @Test("getRewardsBalance completion is invoked on the main thread on success")
    func getRewardsBalance_completionInvokedOnMainThread_onSuccess() async {
        mockAPIClient.cannedResponseBody = BTJSON(value: Self.successResponse)

        // A continuation replaces XCTestExpectation for callback APIs.
        let isMainThread = await withCheckedContinuation { continuation in
            amexClient.getRewardsBalance(forNonce: "fake-nonce", currencyISOCode: "USD") { _, _ in
                continuation.resume(returning: Thread.isMainThread)
            }
        }

        #expect(isMainThread)
    }

    @Test("getRewardsBalance completion is invoked on the main thread on failure")
    func getRewardsBalance_completionInvokedOnMainThread_onFailure() async {
        mockAPIClient.cannedResponseError = NSError(domain: "com.example.error", code: 1, userInfo: nil)

        let isMainThread = await withCheckedContinuation { continuation in
            amexClient.getRewardsBalance(forNonce: "fake-nonce", currencyISOCode: "USD") { _, _ in
                continuation.resume(returning: Thread.isMainThread)
            }
        }

        #expect(isMainThread)
    }
}
