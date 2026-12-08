import Foundation
import XCTest
@testable import BraintreeCore
@testable import BraintreePaymentActions

class BTPaymentActionsClient_IntegrationTests: XCTestCase {
    
    // MARK: - Properties

    // TODO: Switch back to the standard sample merchant (braintree-sample-merchant.herokuapp.com) once it is
    // updated to the current `createPaymentAction` input. For now it rejects the request, so these tests use the
    // demo merchant, which is the host the Demo app uses for sandbox.
    private static let merchantServerURL = "https://braintree-demo-merchant-63b7a2204f6e.herokuapp.com"
    
    var paymentActionsClient: BTPaymentActionsClient!
    var cardRequest: BTCreditCard!
    
    // MARK: - Setup
    override func setUp() {
        super.setUp()
        paymentActionsClient = BTPaymentActionsClient(authorization: BTIntegrationTestsConstants.sandboxClientToken)
        
        cardRequest = BTCreditCard(
            cardNumber: "4111111111111111",
            expirationMonth: "12",
            expirationYear: Helpers.shared.futureYear(),
            cvv: "123",
            cardholderName: "Cookie Monster"
        )
    }
    
    // MARK: - submitForPaymentAction
    
    func testSubmitForPaymentAction_autoConfirmAutoCapture_returnsProcessingResult() async throws {
        let client = try await makePaymentActionsClient(confirmationMethod: "AUTOMATIC", captureMethod: "AUTOMATIC")
        let result = try await client.submitForPaymentAction(cardRequest)

        XCTAssertEqual(result.type, .completed)
    }

    func testSubmitForPaymentAction_manualConfirmAutoCapture_returnServerActionRequiredConfirm() async throws {
        let client = try await makePaymentActionsClient(confirmationMethod: "MANUAL", captureMethod: "AUTOMATIC")
        let result = try await client.submitForPaymentAction(cardRequest)

        XCTAssertEqual(result.type, .serverActionRequired)
        let serverActionResult = try XCTUnwrap(result as? BTServerActionRequiredResult)
        XCTAssertEqual(serverActionResult.serverAction, .confirm)
    }

    func testSubmitForPaymentAction_autoConfirmManualCapture_returnsProcessingResult() async throws {
        let client = try await makePaymentActionsClient(confirmationMethod: "AUTOMATIC", captureMethod: "MANUAL")
        let result = try await client.submitForPaymentAction(cardRequest)

        XCTAssertEqual(result.type, .serverActionRequired)
        let serverActionResult = try XCTUnwrap(result as? BTServerActionRequiredResult)
        XCTAssertEqual(serverActionResult.serverAction, .capture)
    }

    func testSubmitForPaymentAction_flow4_manualConfirmManualCapture_returnsServerActionRequiredConfirm() async throws {
        let client = try await makePaymentActionsClient(confirmationMethod: "MANUAL", captureMethod: "MANUAL")
        let result = try await client.submitForPaymentAction(cardRequest)

        XCTAssertEqual(result.type, .serverActionRequired)
        let serverActionResult = try XCTUnwrap(result as? BTServerActionRequiredResult)
        XCTAssertEqual(serverActionResult.serverAction, .confirm)
    }

    // MARK: - handleNextAction

    func testHandleNextAction_manualConfirmAutoCapture_afterServerConfirm_completes() async throws {
        // TODO: Remove once sandbox supports the `paymentAction` self-fetch (no id): it currently returns an internal error.
        throw XCTSkip("Blocked: sandbox `paymentAction` query without an id returns an internal error")
        let (client, paymentActionID) = try await makePaymentAction(confirmationMethod: "MANUAL", captureMethod: "AUTOMATIC")

        let submitResult = try await client.submitForPaymentAction(cardRequest)
        XCTAssertEqual((submitResult as? BTServerActionRequiredResult)?.serverAction, .confirm)

        try await confirmOnMerchantServer(paymentActionID: paymentActionID)
        let result = try await client.handleNextAction()

        XCTAssertEqual(result.type, .completed)
        XCTAssertEqual(result.id, paymentActionID)
    }

    // MARK: - Failure Path

    func testSubmitForPaymentAction_usingTokenizationKey_throwsClientTokenRequired() async throws {
        let client = BTPaymentActionsClient(authorization: BTIntegrationTestsConstants.sandboxTokenizationKey)

        do {
            _ = try await client.submitForPaymentAction(cardRequest)
            XCTFail("Expected an error to be thrown")
        } catch {
            XCTAssertEqual(error as? BTPaymentActionError, .clientTokenRequired)
        }
    }

    // MARK: Helpers
    
    /// Fetches a client token configured for the given confirm/capture combination and builds a fresh `BTPaymentActionsClient` from it.
    /// The sever decides which flow triggers based on these parameters, so the same test card works for all four combinations.
    private func makePaymentActionsClient(
        confirmationMethod: String,
        captureMethod: String
    ) async throws -> BTPaymentActionsClient {
        try await makePaymentAction(confirmationMethod: confirmationMethod, captureMethod: captureMethod).client
    }

    /// Like `makePaymentActionsClient`, but also returns the new Payment Action's ID, which the merchant server needs to confirm it.
    private func makePaymentAction(
        confirmationMethod: String,
        captureMethod: String
    ) async throws -> (client: BTPaymentActionsClient, paymentActionID: String) {
        let response = try await fetchPaymentActionClientToken(
            confirmationMethod: confirmationMethod,
            captureMethod: captureMethod
        )
        return (BTPaymentActionsClient(authorization: response.clientToken), response.paymentAction.id)
    }

    /// Plays the merchant server confirming a Payment Action, through the sample merchant's `/complete_transaction` route.
    private func confirmOnMerchantServer(paymentActionID: String) async throws {
        guard var urlComponents = URLComponents(string: Self.merchantServerURL + "/complete_transaction") else {
            return
        }
        urlComponents.queryItems = [URLQueryItem(name: "payment_action_id", value: paymentActionID)]
        guard let url = urlComponents.url else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let (data, response) = try await URLSession.shared.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        XCTAssertTrue(
            (200..<300).contains(statusCode),
            "Confirm failed with status \(statusCode): \(String(data: data, encoding: .utf8) ?? "")"
        )
    }

    /// Standalone port of `BraintreeDemoMerchantAPIClient.fetchPaymentActionClientToken`, kept local to this test target.
    private func fetchPaymentActionClientToken(
        amount: String = "10.00",
        merchantAccountID: String = "stch2nfdfwszytw5",
        confirmationMethod: String,
        captureMethod: String
    ) async throws -> PaymentActionClientTokenResponse {
        guard var urlComponents = URLComponents(string: Self.merchantServerURL + "/create_payment_action") else {
            throw NSError(
                domain: "BTPaymentActionsClient_IntegrationTests",
                code: 0,
                userInfo: [
                    NSLocalizedDescriptionKey: "Could not construct create_payment_action URL"
                ]
            )
        }
        urlComponents.queryItems = [
            URLQueryItem(name: "amount", value: amount),
            URLQueryItem(name: "merchant_account_id", value: merchantAccountID),
            URLQueryItem(name: "confirmation_method", value: confirmationMethod),
            URLQueryItem(name: "capture_method", value: captureMethod)
        ]
        
        guard let url = urlComponents.url else {
            throw NSError(
                domain: "BTPaymentActionsClient_IntegrationTests",
                code: 0,
                userInfo: [
                    NSLocalizedDescriptionKey: "Could not build URL from components"
                ]
            )
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        
        let (data, _) = try await URLSession.shared.data(for: request)
        
        let jsonDecoder = JSONDecoder()
        jsonDecoder.keyDecodingStrategy = .convertFromSnakeCase
        
        do {
            return try jsonDecoder.decode(PaymentActionClientTokenResponse.self, from: data)
        } catch {
            let rawBody = String(data: data, encoding: .utf8) ?? "<undecodable body>"
            throw NSError(
                domain: "BTPaymentActionsClient_IntegrationTests",
                code: 0,
                userInfo: [
                    NSLocalizedDescriptionKey: "Failed to decode PaymentActionClientTokenResponse: \(error). Raw body: \(rawBody)"
                ]
            )
        }
    }
    
    /// Mirrors `BraintreeDemoMerchantAPIClient.PaymentActionResponse` / `PaymentActionDetail`
    /// kept local to this test target to avoid a dependency on the Demo app.
    private struct PaymentActionClientTokenResponse: Codable {
        let clientToken: String
        let paymentAction: PaymentActionDetail
    }
    
    private struct PaymentActionDetail: Codable {
        let id: String
        let status: String
    }
}
