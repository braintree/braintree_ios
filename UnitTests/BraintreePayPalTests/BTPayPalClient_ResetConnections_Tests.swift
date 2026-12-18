import Testing
import Foundation
@_spi(BraintreeUIComponents) @testable import BraintreePayPal
@testable import BraintreeTestShared
@testable import BraintreeCore

@Suite("BTPayPalClient handleReturn connection reset")
struct BTPayPalClient_ResetConnections_Tests {

    @MainActor
    @Test("handleReturn resets stale connections before tokenizing")
    func handleReturn_resetsConnectionsBeforeTokenizing() async throws {
        let mockAPIClient = MockAPIClient(authorization: "development_tokenization_key")
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paypalAccounts": [["nonce": "a-nonce", "type": "PayPalAccount"]]
        ])
        let payPalClient = BTPayPalClient(
            authorization: "development_testing_integration_merchant_id",
            universalLink: URL(string: "https://www.paypal.com")!
        )
        payPalClient.apiClient = mockAPIClient
        payPalClient.payPalRequest = BTPayPalVaultRequest()

        let returnURL = try #require(URL(string: "bar://onetouch/v1/success?token=hermes_token"))
        _ = try await payPalClient.handleReturn(returnURL, paymentType: .vault)

        #expect(mockAPIClient.resetConnectionsCallCount == 1)
        #expect(mockAPIClient.lastPOSTPath == "/v1/payment_methods/paypal_accounts")
    }

    @MainActor
    @Test("handleReturn does not reset connections when the user cancels")
    func handleReturn_whenCanceled_doesNotResetConnections() async {
        let mockAPIClient = MockAPIClient(authorization: "development_tokenization_key")
        let payPalClient = BTPayPalClient(
            authorization: "development_testing_integration_merchant_id",
            universalLink: URL(string: "https://www.paypal.com")!
        )
        payPalClient.apiClient = mockAPIClient

        let returnURL = URL(string: "bar://onetouch/v1/cancel?token=hermes_token")!
        _ = try? await payPalClient.handleReturn(returnURL, paymentType: .checkout)

        #expect(mockAPIClient.resetConnectionsCallCount == 0)
    }
}
