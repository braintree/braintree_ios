import UIKit
import XCTest
@_spi(BraintreeUIComponents) @testable import BraintreePayPal
@testable import BraintreeTestShared
@testable import BraintreeCore

class BTPayPalClient_Tests: XCTestCase {
    var mockAPIClient: MockAPIClient!
    var payPalClient: BTPayPalClient!
    var mockWebAuthenticationSession: MockWebAuthenticationSession!
    let authorization: String = "development_testing_integration_merchant_id"

    override func setUp() {
        super.setUp()

        mockAPIClient = MockAPIClient(authorization: "development_tokenization_key")
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [
            "paypalEnabled": true,
            "paypal": ["environment": "offline"],
            "merchantId": "testMerchantId"
        ] as [String: Any])
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": ["redirectUrl": "http://fakeURL.com"]
        ])
        payPalClient = BTPayPalClient(authorization: authorization, universalLink: URL(string: "https://www.paypal.com")!)
        payPalClient.apiClient = mockAPIClient
        mockWebAuthenticationSession = MockWebAuthenticationSession()
        payPalClient.webAuthenticationSession = mockWebAuthenticationSession
    }

    func testTokenizePayPalAccount_whenRemoteConfigurationFetchFails_callsBackWithConfigurationError() {
        mockAPIClient.cannedConfigurationResponseBody = nil
        mockAPIClient.cannedConfigurationResponseError = BTPayPalError.fetchConfigurationFailed as NSError

        let request = BTPayPalCheckoutRequest(amount: "1")
        let expectation = expectation(description: "Checkout fails with error")

        payPalClient.tokenize(request) { nonce, error in
            guard let error = error as NSError? else { XCTFail(); return }
            XCTAssertNil(nonce)
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.fetchConfigurationFailed.errorCode)
            XCTAssertEqual(error.localizedDescription, BTPayPalError.fetchConfigurationFailed.errorDescription)
            expectation.fulfill()
        }

        self.waitForExpectations(timeout: 1)
    }

    func testTokenizePayPalAccount_whenPayPalNotEnabledInConfiguration_callsBackWithError() {
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [
            "paypalEnabled": false
        ])

        let request = BTPayPalCheckoutRequest(amount: "1")
        let expectation = expectation(description: "Checkout fails with error")

        payPalClient.tokenize(request) { nonce, error in
            guard let error = error as NSError? else { XCTFail(); return }
            XCTAssertNil(nonce)
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.disabled.errorCode)
            XCTAssertEqual(error.localizedDescription, "PayPal is not enabled for this merchant. Enable PayPal for this merchant in the Braintree Control Panel.")
            expectation.fulfill()
        }

        self.waitForExpectations(timeout: 1)
    }

    // MARK: - POST request to Hermes endpoint

    @MainActor
    func testTokenizePayPalAccount_checkout_whenRemoteConfigurationFetchSucceeds_postsToCorrectEndpoint() {
        let checkoutRequest = BTPayPalCheckoutRequest(
            amount: "1",
            campaigns: [
                BTPayPalCampaign(id: "campaign-123-id"),
                BTPayPalCampaign(id: "campaign-456-id")
            ]
        )
        checkoutRequest.intent = .sale

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(checkoutRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertEqual("v1/paypal_hermes/create_payment_resource", mockAPIClient.lastPOSTPath)
        guard let lastPostParameters = mockAPIClient.lastPOSTParameters else { XCTFail(); return }

        XCTAssertEqual(lastPostParameters["intent"] as? String, "sale")
        XCTAssertEqual(lastPostParameters["amount"] as? String, "1")

        guard let payPalCampaigns = lastPostParameters["paypal_campaigns"] as? [[String: Any]] else {
            XCTFail()
            return
        }

        XCTAssertEqual(payPalCampaigns.count, 2)
        XCTAssertEqual(payPalCampaigns[0]["id"] as? String, "campaign-123-id")
        XCTAssertEqual(payPalCampaigns[1]["id"] as? String, "campaign-456-id")
        XCTAssertEqual(lastPostParameters["return_url"] as? String, "sdk.ios.braintree://onetouch/v1/success")
        XCTAssertEqual(lastPostParameters["cancel_url"] as? String, "sdk.ios.braintree://onetouch/v1/cancel")
    }

    @MainActor
    func testTokenizePayPalAccount_vault_whenRemoteConfigurationFetchSucceeds_postsToCorrectEndpoint() {
        let vaultRequest = BTPayPalVaultRequest()
        vaultRequest.billingAgreementDescription = "description"

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertEqual("v1/paypal_hermes/setup_billing_agreement", mockAPIClient.lastPOSTPath)
        guard let lastPostParameters = mockAPIClient.lastPOSTParameters else { XCTFail(); return }

        XCTAssertEqual(lastPostParameters["description"] as? String, "description")
        XCTAssertEqual(lastPostParameters["return_url"] as? String, "sdk.ios.braintree://onetouch/v1/success")
        XCTAssertEqual(lastPostParameters["cancel_url"] as? String, "sdk.ios.braintree://onetouch/v1/cancel")
    }

    func testTokenizePayPalAccount_whenPostRequestContainsError_callsBackWithError() {
        let stubJSONResponse = BTJSON(
            value: [
                "paymentResource" : [
                    "errorDetails" : [
                        "issue": "A fake error issue"
                    ]
                ]
            ]
        )

        let stubError = NSError(
            domain: BTPayPalError.errorDomain,
            code: BTPayPalError.httpPostRequestError([:]).errorCode,
            userInfo: [
                BTCoreConstants.jsonResponseBodyKey: stubJSONResponse
            ]
        )

        mockAPIClient.cannedResponseError = stubError

        let dummyRequest = BTPayPalCheckoutRequest(amount: "1")
        let expectation = expectation(description: "Checkout fails with error")
        payPalClient.tokenize(dummyRequest) { _, error in
            guard let error = error as NSError? else { XCTFail(); return }
            XCTAssertNotNil(error)
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.httpPostRequestError([:]).errorCode)
            XCTAssertTrue(error.localizedDescription.contains("A fake error issue"), "error description should contain the fake error issue")
            expectation.fulfill()
        }
        self.waitForExpectations(timeout: 1)
    }

    // MARK: - PayPal approval URL to present in browser

    @MainActor
    func testTokenizePayPalAccount_checkout_whenUserActionIsNotSet_approvalUrlIsNotModified() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.paypal.com/checkout?EC-Token=EC-Random-Value"
            ]
        ])

        let request = BTPayPalCheckoutRequest(amount: "1")
        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertEqual("https://www.paypal.com/checkout?EC-Token=EC-Random-Value", payPalClient.approvalURL?.absoluteString)
    }

    @MainActor
    func testTokenizePayPalAccount_vault_whenUserActionIsNotSet_approvalUrlIsNotModified() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "approvalUrl": "https://checkout.paypal.com/one-touch-login-sandbox"
            ]
        ])

        let request = BTPayPalVaultRequest()
        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertEqual("https://checkout.paypal.com/one-touch-login-sandbox", payPalClient.approvalURL?.absoluteString)
    }

    @MainActor
    func testTokenizePayPalAccount_whenUserActionIsSetToDefault_approvalUrlIsNotModified() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.paypal.com/checkout?EC-Token=EC-Random-Value"
            ]
        ])

        let request = BTPayPalCheckoutRequest(amount: "1")
        request.userAction = BTPayPalRequestUserAction.none

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertEqual("https://www.paypal.com/checkout?EC-Token=EC-Random-Value", payPalClient.approvalURL?.absoluteString)
    }

    func testTokenizePayPalAccount_whenApprovalUrlIsNotHTTP_returnsError() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "file://some-url.com"
            ]
        ])

        let request = BTPayPalCheckoutRequest(amount: "1")
        let expectation = expectation(description: "Returns error")

        payPalClient.tokenize(request) { nonce, error in
            XCTAssertNil(nonce)
            XCTAssertEqual((error! as NSError).domain, BTPayPalError.errorDomain)
            XCTAssertEqual((error! as NSError).code, BTPayPalError.asWebAuthenticationSessionURLInvalid("").errorCode)
            XCTAssertEqual((error! as NSError).localizedDescription, "Attempted to open an invalid URL in ASWebAuthenticationSession: file://. Try again or contact Braintree Support.")
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1.0)
    }

    func testTokenizePayPalAccount_whenAllApprovalURLsInvalid_returnsError() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "approvalUrl": "",
                "paypalAppApprovalUrl": ""
            ]
        ])

        let request = BTPayPalCheckoutRequest(amount: "1")
        let expectation = expectation(description: "Returns error")

        payPalClient.tokenize(request) { nonce, error in
            guard let error = error as NSError? else { XCTFail(); return }
            XCTAssertNil(nonce)
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.invalidURL("").errorCode)
            XCTAssertEqual(error.localizedDescription, "An error occurred with retrieving a PayPal URL: Missing approval URL in gateway response.")
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1.0)
    }

    func testTokenize_whenApprovalURLContainsContextID_sendsContextIDInAnalytics() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.paypal.com/checkout?token=EC-Random-Value"
            ]
        ])

        mockWebAuthenticationSession.cannedResponseURL = URL(string: "https://www.paypal.com/checkout/success?token=EC-Random-Value")

        let request = BTPayPalCheckoutRequest(amount: "1")
        let expectation = expectation(description: "web auth completed")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        XCTAssertEqual(mockAPIClient.postedContextID, "EC-Random-Value")
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains("paypal:tokenize:handle-return:started"))
    }
    
    func testTokenize_whenPayPalAppApprovalURLContainsContextID_sendsContextIDAndAppSwitchInAnalytics() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication
        payPalClient.webAuthenticationSession = MockWebAuthenticationSession()
        let token = "BA-Random-Value"

        let vaultRequest = BTPayPalVaultRequest(
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "fake@gmail.com"
        )

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.paypal.com?ba_token=\(token)"
            ]
        ])

        let expectation = expectation(description: "app switch initiated")
        expectation.isInverted = true

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        let returnURL = URL(string: "https://www.merchant-app.com/merchant-path/success?ba_token=\(token)&switch_initiated_time=1234567890")!
        payPalClient.handleReturnURL(returnURL)

        XCTAssertEqual(mockAPIClient.postedContextID, "BA-Random-Value")
        XCTAssertEqual(mockAPIClient.postedDidEnablePayPalAppSwitch, true)
        XCTAssertEqual(mockAPIClient.postedDidPayPalServerAttemptAppSwitch, true)
        XCTAssertEqual(payPalClient.clientMetadataIDs["BA-Random-Value"], "BA-Random-Value")
    }

    @MainActor
    func testTokenize_whenApprovalURLDoesNotContainContextID_doesNotSendContextIDInAnalytics() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.paypal.com/checkout?token="
            ]
        ])

        let request = BTPayPalCheckoutRequest(amount: "1")
        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertNil(mockAPIClient.postedContextID)
    }

    func testTokenize_whenApprovalURLContainsECAndBAToken_sendsBATokenAsContextIDAndAppSwitchInAnalytics() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.paypal.com/checkout?token=EC-Random-Value&ba_token=BA-Random-Value"
            ]
        ])

        mockWebAuthenticationSession.cannedResponseURL = URL(string: "https://www.paypal.com/checkout/success?ba_token=BA-Random-Value")

        let request = BTPayPalCheckoutRequest(amount: "1")
        let expectation = expectation(description: "web auth completed")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        XCTAssertEqual(mockAPIClient.postedContextID, "BA-Random-Value")
        XCTAssertEqual(mockAPIClient.postedDidEnablePayPalAppSwitch, false)
        XCTAssertEqual(mockAPIClient.postedDidPayPalServerAttemptAppSwitch, false)
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains("paypal:tokenize:handle-return:started"))
    }

    func testTokenize_whenApprovalUrlContainsBAToken_sendsBATokenAsContextIDAndAppSwitchInAnalytics() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "approvalUrl": "https://www.paypal.com/agreements/approve?ba_token=A_FAKE_BA_TOKEN"
            ]
        ])

        let mockWebAuthenticationSession = MockWebAuthenticationSession()
        mockWebAuthenticationSession.cannedResponseURL = URL(string: "sdk.ios.braintree://onetouch/v1/success?ba_token=A_FAKE_BA_TOKEN")
        payPalClient.webAuthenticationSession = mockWebAuthenticationSession

        let request = BTPayPalVaultRequest()
        let expectation = expectation(description: "web auth completed")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        XCTAssertEqual(mockAPIClient.postedContextID, "A_FAKE_BA_TOKEN")
        XCTAssertEqual(mockAPIClient.postedDidEnablePayPalAppSwitch, false)
        XCTAssertEqual(mockAPIClient.postedDidPayPalServerAttemptAppSwitch, false)
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains("paypal:tokenize:handle-return:started"))
    }
    
    func testTokenize_whenApprovalURLContainsExperiment_doesNotRenderWASPopup() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.paypal.com/checkout?token=ec-random-value&experiment=InAppBrowserNoPopup"
            ]
        ])

        let mockWebAuthenticationSession = MockWebAuthenticationSession()
        mockWebAuthenticationSession.cannedResponseURL = URL(string: "sdk.ios.braintree://onetouch/v1/success?token=ec-random-value")
        payPalClient.webAuthenticationSession = mockWebAuthenticationSession

        let request = BTPayPalCheckoutRequest(amount: "10.00")
        let expectation = expectation(description: "web auth completed")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        if let disableWASPopup = mockWebAuthenticationSession.prefersEphemeralWebBrowserSession {
            XCTAssertTrue(disableWASPopup)
        }
        XCTAssertEqual(mockAPIClient.postedContextID, "ec-random-value")
        XCTAssertEqual(mockAPIClient.postedDidEnablePayPalAppSwitch, false)
        XCTAssertEqual(mockAPIClient.postedDidPayPalServerAttemptAppSwitch, false)
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains("paypal:tokenize:handle-return:started"))
        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains("paypal:tokenize:browser-login:alert-canceled"))
    }
    
    func testTokenize_whenApprovalURLContainsWASExperimentANDUserCancelsOutOfFlow_sendsCorrectAnalyticEvents() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.paypal.com/checkout?token=ec-random-value&experiment=InAppBrowserNoPopup"
            ]
        ])

        let mockWebAuthenticationSession = MockWebAuthenticationSession()
        mockWebAuthenticationSession.cannedResponseURL = URL(string: "sdk.ios.braintree://onetouch/v1/cancel?token=ec-random-value")
        payPalClient.webAuthenticationSession = mockWebAuthenticationSession

        let request = BTPayPalCheckoutRequest(amount: "10.00")
        let expectation = expectation(description: "web auth completed")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents.first!, BTPayPalAnalytics.tokenizeStarted)
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.browserPresentationSucceeded))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.handleReturnStarted))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.browserLoginCanceled))
        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.browserLoginAlertCanceled))
    }
    
    func testTokenize_whenApprovalURLIsWebBrowserRedirectType_sendsBrowserPresentationStartedEvent() {
        let approvalURL = "https://www.paypal.com/agreements/approve?ba_token=A_FAKE_BA_TOKEN"
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "approvalUrl": "https://www.paypal.com/agreements/approve?ba_token=A_FAKE_BA_TOKEN"
            ]
        ])

        let request = BTPayPalCheckoutRequest(amount: "10.00")
        let returnURL = URL(string: "sdk.ios.braintree://onetouch/v1/success?ba_token=A_FAKE_BA_TOKEN")
        mockWebAuthenticationSession.cannedResponseURL = URL(string: "sdk.ios.braintree://onetouch/v1/success?ba_token=A_FAKE_BA_TOKEN")
        let expectation = expectation(description: "web auth completed")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        XCTAssertEqual(mockAPIClient.postedContextID, "A_FAKE_BA_TOKEN")
        XCTAssertEqual(mockAPIClient.postedDidEnablePayPalAppSwitch, false)
        XCTAssertEqual(mockAPIClient.postedDidPayPalServerAttemptAppSwitch, false)
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains("paypal:tokenize:browser-presentation:started"))
        XCTAssertEqual(mockAPIClient.postedAppSwitchURL["paypal:tokenize:browser-presentation:started"], approvalURL)
        XCTAssertEqual(mockAPIClient.postedAppSwitchURL["paypal:tokenize:handle-return:started"], returnURL?.absoluteString)
    }

    // MARK: - Browser switch

    func testTokenizePayPalAccount_whenPayPalPayLaterOffered_performsSwitchCorrectly() {
        let request = BTPayPalCheckoutRequest(amount: "1")
        request.currencyCode = "GBP"
        request.offerPayLater = true

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertNotNil(payPalClient.webAuthenticationSession)

        // Ensure the payment resource had the correct parameters
        XCTAssertEqual("v1/paypal_hermes/create_payment_resource", mockAPIClient.lastPOSTPath)
        guard let lastPostParameters = mockAPIClient.lastPOSTParameters else {
            XCTFail()
            return
        }
        XCTAssertEqual(lastPostParameters["offer_pay_later"] as? Bool, true)

        // Make sure analytics event was sent when switch occurred
        let postedAnalyticsEvents = mockAPIClient.postedAnalyticsEvents

        XCTAssertTrue(postedAnalyticsEvents.contains(BTPayPalAnalytics.browserPresentationSucceeded))
    }

    func testTokenizePayPalAccount_whenPayPalCreditOffered_performsSwitchCorrectly() {
        let request = BTPayPalVaultRequest()
        request.offerCredit = true

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertNotNil(payPalClient.webAuthenticationSession)

        // Ensure the payment resource had the correct parameters
        XCTAssertEqual("v1/paypal_hermes/setup_billing_agreement", mockAPIClient.lastPOSTPath)
        guard let lastPostParameters = mockAPIClient.lastPOSTParameters else {
            XCTFail()
            return
        }
        XCTAssertEqual(lastPostParameters["offer_paypal_credit"] as? Bool, true)

        // Make sure analytics event was sent when switch occurred
        let postedAnalyticsEvents = mockAPIClient.postedAnalyticsEvents
        let postedAppSwitchURLs = mockAPIClient.postedAppSwitchURL

        XCTAssertTrue(postedAnalyticsEvents.contains(BTPayPalAnalytics.browserPresentationSucceeded))
        XCTAssertEqual(postedAppSwitchURLs[BTPayPalAnalytics.browserPresentationSucceeded], "http://fakeURL.com")
    }
    
    func testTokenize_whenSessionIsDuplicated_sendsDuplicateRequestAnalyticsEvent() {
        let request = BTPayPalVaultRequest()
        mockWebAuthenticationSession.cannedSessionDidDuplicate = true

        let expectation = expectation(description: "browser switch initiated")
        expectation.isInverted = true

        payPalClient.tokenize(request) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        let postedAnalyticsEvents = mockAPIClient.postedAnalyticsEvents
        let postedAppSwitchURLs = mockAPIClient.postedAppSwitchURL

        XCTAssertTrue(postedAnalyticsEvents.contains(BTPayPalAnalytics.tokenizeDuplicateRequest))
        XCTAssertEqual(postedAppSwitchURLs[BTPayPalAnalytics.tokenizeDuplicateRequest], "http://fakeURL.com")
    }

    // MARK: - handleBrowserSwitchReturn

    @MainActor
    func testHandleBrowserSwitchReturn_whenBrowserSwitchCancels_callsBackWithNoResultAndError() async {
        let returnURL = URL(string: "bar://onetouch/v1/cancel?token=hermes_token")!

        do {
            _ = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)
            XCTFail("Expected error to be thrown")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.canceled.errorCode)
            XCTAssertEqual(error.localizedDescription, BTPayPalError.canceled.errorDescription)
        }
    }

    @MainActor
    func testHandleBrowserSwitchReturn_whenBrowserSwitchHasInvalidReturnURL_callsBackWithError() async {
        let returnURL = URL(string: "bar://onetouch/v1/invalid")!

        do {
            _ = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)
            XCTFail("Expected error to be thrown")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.invalidURLAction.errorCode)
            XCTAssertEqual(error.localizedDescription, BTPayPalError.invalidURLAction.errorDescription)
        }
    }

    @MainActor
    func testHandleBrowserSwitchReturn_whenBrowserSwitchSucceeds_tokenizesPayPalCheckout() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paypalAccounts": [
                [
                    "nonce": "a-nonce",
                    "type": "PayPalAccount"
                ]
            ]
        ])

        let returnURL = URL(string: "bar://onetouch/v1/success?token=hermes_token")!

        let payPalRequest = BTPayPalVaultRequest()
        payPalClient.payPalRequest = payPalRequest

        _ = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)

        XCTAssertEqual(mockAPIClient.lastPOSTPath, "/v1/payment_methods/paypal_accounts")

        let lastPostParameters = mockAPIClient.lastPOSTParameters!
        let paypalAccount = lastPostParameters["paypal_account"] as! [String:Any]
        let options = paypalAccount["options"] as! [String:Any]
        XCTAssertFalse(options["validate"] as! Bool)
    }

    @MainActor
    func testHandleBrowserSwitchReturn_whenBrowserSwitchSucceeds_intentShouldExistAsPayPalAccountParameter() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paypalAccounts": [
                [
                    "nonce": "a-nonce",
                    "type": "PayPalAccount"
                ]
            ]
        ])

        let payPalRequest = BTPayPalCheckoutRequest(amount: "1.34")
        payPalRequest.intent = .sale
        let token = "hermes_token"
        payPalClient.clientMetadataIDs = [token: "fake-client-metadata-id"]
        payPalClient.payPalRequest = payPalRequest

        let returnURL = URL(string: "bar://onetouch/v1/success?token=\(token)")!
        _ = try await payPalClient.handleReturn(returnURL, paymentType: payPalRequest.paymentType)

        XCTAssertEqual(mockAPIClient.lastPOSTPath, "/v1/payment_methods/paypal_accounts")

        let lastPostParameters = mockAPIClient.lastPOSTParameters!
        let paypalAccount = lastPostParameters["paypal_account"] as! [String: Any]
        XCTAssertEqual(paypalAccount["intent"] as? String, "sale")

        let options = paypalAccount["options"] as! [String: Any]
        XCTAssertFalse(options["validate"] as! Bool)
    }

    @MainActor
    func testHandleBrowserSwitchReturn_whenBrowserSwitchSucceeds_intentShouldBeNilForVaultRequests() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paypalAccounts": [
                [
                    "nonce": "a-nonce",
                    "type": "PayPalAccount"
                ]
            ]
        ])

        let payPalRequest = BTPayPalVaultRequest()
        let returnURL = URL(string: "bar://onetouch/v1/success?ec-token=ec_token")!

        payPalClient.payPalRequest = payPalRequest
        _ = try await payPalClient.handleReturn(returnURL, paymentType: payPalRequest.paymentType)

        XCTAssertEqual(mockAPIClient.lastPOSTPath, "/v1/payment_methods/paypal_accounts")

        let lastPostParameters = mockAPIClient.lastPOSTParameters!
        let paypalAccount = lastPostParameters["paypal_account"] as! [String: Any]
        XCTAssertNil(paypalAccount["intent"])
    }

    @MainActor
    func testHandleBrowserSwitchReturn_whenBrowserSwitchSucceeds_merchantAccountIdIsSet() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paypalAccounts": [
                [
                    "nonce": "a-nonce",
                    "type": "PayPalAccount"
                ]
            ]
        ])

        let merchantAccountID = "alternate-merchant-account-id"
        payPalClient.payPalRequest = BTPayPalCheckoutRequest(amount: "1.34", merchantAccountID: merchantAccountID)

        let returnURL = URL(string: "bar://onetouch/v1/success?token=hermes_token")!
        _ = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)

        XCTAssertEqual(mockAPIClient.lastPOSTPath, "/v1/payment_methods/paypal_accounts")
        let lastPostParameters = mockAPIClient.lastPOSTParameters!
        XCTAssertEqual(lastPostParameters["merchant_account_id"] as? String, merchantAccountID)
    }

    @MainActor
    func testHandleBrowserSwitchReturn_whenCreditFinancingNotReturned_shouldNotSendCreditAcceptedAnalyticsEvent() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [ "paypalAccounts":
            [
                [
                    "description": "jane.doe@example.com",
                    "details": [
                        "email": "jane.doe@example.com",
                    ],
                    "nonce": "a-nonce",
                    "type": "PayPalAccount",
                    ] as [String: Any]
                ]
        ])
        payPalClient.payPalRequest = BTPayPalCheckoutRequest(amount: "1.34")

        let returnURL = URL(string: "bar://onetouch/v1/success?token=hermes_token")!
        _ = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)

        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains("ios.paypal-single-payment.credit.accepted"))
    }

    @MainActor
    func testHandleBrowserSwitchReturn_whenNonceIsNotCreated_returnsError() async {
        mockAPIClient.cannedResponseBody = BTJSON(value: ["not-a-paypalAccount"])
        payPalClient.payPalRequest = BTPayPalCheckoutRequest(amount: "1.34")

        let returnURL = URL(string: "bar://onetouch/v1/success?token=hermes_token")!
        do {
            _ = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)
            XCTFail("Expected error to be thrown")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.failedToCreateNonce.errorCode)
            XCTAssertEqual(error.localizedDescription, BTPayPalError.failedToCreateNonce.localizedDescription)
        }
    }

    @MainActor
    func testHandleBrowserSwitchReturn_whenBrowserSwitchSucceeds_parametersAreConstructedAsExpected() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paypalAccounts": [
                [
                    "nonce": "a-nonce",
                    "type": "PayPalAccount"
                ]
            ]
        ])

        let merchantAccountID = "alternate-merchant-account-id"
        payPalClient.payPalRequest = BTPayPalCheckoutRequest(amount: "1.34", merchantAccountID: merchantAccountID)
        let token = "hermes_token"
        payPalClient.clientMetadataIDs = [token: "a-fake-cmid"]

        let returnURL = URL(string: "bar://onetouch/v1/success?token=\(token)")!
        _ = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)

        let lastPostParameters = mockAPIClient.lastPOSTParameters!
        XCTAssertEqual(lastPostParameters["merchant_account_id"] as? String, merchantAccountID)

        let account = lastPostParameters["paypal_account"] as? [String: Any]
        XCTAssertEqual(account?["response_type"] as? String, "web")
        XCTAssertEqual(account?["correlation_id"] as? String, "a-fake-cmid")
        XCTAssertEqual(account?["options"] as? [String: Bool], ["validate": false])
        XCTAssertEqual(account?["intent"] as? String, (payPalClient.payPalRequest as? BTPayPalCheckoutRequest)?.intent.stringValue)

        let client = account?["client"] as? [String: String]
        XCTAssertEqual(client?["platform"], "iOS")
        XCTAssertEqual(client?["product_name"], "PayPal")
        XCTAssertEqual(client?["paypal_sdk_version"], "version")

        let response = account?["response"] as? [String: String]
        XCTAssertEqual(response?["webURL"], "bar://onetouch/v1/success?token=hermes_token")
    }
    
    @MainActor
    func testHandleBrowserSwitchReturn_whenSuccessURL_sendsAnalytics() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paypalAccounts": [
                [
                    "nonce": "a-nonce",
                    "type": "PayPalAccount"
                ]
            ]
        ])

        let returnURL = URL(string: "bar://onetouch/v1/success?token=hermes_token")!

        let payPalRequest = BTPayPalVaultRequest()
        payPalClient.payPalRequest = payPalRequest

        _ = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)

        XCTAssertEqual(mockAPIClient.lastPOSTPath, "/v1/payment_methods/paypal_accounts")
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.handleReturnStarted))
        XCTAssertEqual(mockAPIClient.postedAppSwitchURL[BTPayPalAnalytics.handleReturnStarted], returnURL.absoluteString)
    }

    // MARK: - Tokenization

    @MainActor
    func testHandleBrowserSwitchReturn_whenBrowserSwitchSucceeds_sendsCorrectParametersForTokenization() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paypalAccounts": [
                [
                    "nonce": "a-nonce",
                    "type": "PayPalAccount"
                ]
            ]
        ])

        let returnURL = URL(string: "bar://onetouch/v1/success?token=hermes_token")!

        let payPalRequest = BTPayPalVaultRequest()
        payPalClient.payPalRequest = payPalRequest

        _ = try await payPalClient.handleReturn(returnURL, paymentType: .vault)

        XCTAssertEqual(mockAPIClient.lastPOSTPath, "/v1/payment_methods/paypal_accounts")
        guard let lastPostParameters = mockAPIClient.lastPOSTParameters else {
            XCTFail()
            return
        }
        guard let paypalAccount = lastPostParameters["paypal_account"] as? [String:Any] else {
            XCTFail()
            return
        }

        let client = paypalAccount["client"] as? [String:String]
        XCTAssertEqual(client?["paypal_sdk_version"], "version")
        XCTAssertEqual(client?["platform"], "iOS")
        XCTAssertEqual(client?["product_name"], "PayPal")

        let response = paypalAccount["response"] as? [String:String]
        XCTAssertEqual(response?["webURL"], "bar://onetouch/v1/success?token=hermes_token")

        XCTAssertEqual(paypalAccount["response_type"] as? String, "web")
    }

    @MainActor
    func testTokenizedPayPalAccount_containsPayerInfo() async throws {
        let checkoutResponse = [
            "paypalAccounts": [
                [
                    "nonce": "a-nonce",
                    "description": "A description",
                    "details": [
                        "email": "hello@world.com",
                        "payerInfo": [
                            "firstName": "Some",
                            "lastName": "Dude",
                            "phone": "867-5309",
                            "payerId": "FAKE-PAYER-ID",
                            "accountAddress": [
                                "street1": "1 Foo Ct",
                                "street2": "Apt Bar",
                                "city": "Fubar",
                                "state": "FU",
                                "postalCode": "42",
                                "country": "USA"
                            ],
                            "billingAddress": [
                                "recipientName": "Bar Foo",
                                "line1": "2 Foo Ct",
                                "line2": "Apt Foo",
                                "city": "Barfoo",
                                "state": "BF",
                                "postalCode": "24",
                                "countryCode": "ASU"
                            ],
                            "shippingAddress": [
                                "recipientName": "Some Dude",
                                "line1": "3 Foo Ct",
                                "line2": "Apt 5",
                                "city": "Dudeville",
                                "state": "CA",
                                "postalCode": "24",
                                "countryCode": "US"
                            ]
                        ] as [String: Any]
                    ] as [String: Any]
                ] as [String: Any]
            ]
        ]

        mockAPIClient.cannedResponseBody = BTJSON(value: checkoutResponse as [String : AnyObject])

        let returnURL = URL(string: "bar://onetouch/v1/success?token=hermes_token")!

        let payPalRequest = BTPayPalVaultRequest()
        payPalClient.payPalRequest = payPalRequest

        let tokenizedPayPalAccount = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)

        XCTAssertEqual(tokenizedPayPalAccount.nonce, "a-nonce")
        XCTAssertEqual(tokenizedPayPalAccount.firstName, "Some")
        XCTAssertEqual(tokenizedPayPalAccount.lastName, "Dude")
        XCTAssertEqual(tokenizedPayPalAccount.phone, "867-5309")
        XCTAssertEqual(tokenizedPayPalAccount.email, "hello@world.com")
        XCTAssertEqual(tokenizedPayPalAccount.payerID, "FAKE-PAYER-ID")

        let billingAddress = tokenizedPayPalAccount.billingAddress!
        XCTAssertEqual(billingAddress.recipientName, "Bar Foo")
        XCTAssertEqual(billingAddress.streetAddress, "2 Foo Ct")
        XCTAssertEqual(billingAddress.extendedAddress, "Apt Foo")
        XCTAssertEqual(billingAddress.locality, "Barfoo")
        XCTAssertEqual(billingAddress.region, "BF")
        XCTAssertEqual(billingAddress.postalCode, "24")
        XCTAssertEqual(billingAddress.countryCodeAlpha2, "ASU")

        let shippingAddress = tokenizedPayPalAccount.shippingAddress!
        XCTAssertEqual(shippingAddress.recipientName, "Some Dude")
        XCTAssertEqual(shippingAddress.streetAddress, "3 Foo Ct")
        XCTAssertEqual(shippingAddress.extendedAddress, "Apt 5")
        XCTAssertEqual(shippingAddress.locality, "Dudeville")
        XCTAssertEqual(shippingAddress.region, "CA")
        XCTAssertEqual(shippingAddress.postalCode, "24")
        XCTAssertEqual(shippingAddress.countryCodeAlpha2, "US")
    }

    @MainActor
    func testTokenizedPayPalAccount_whenTokenizationResponseDoesNotHaveShippingAddress_returnsAccountAddressAsShippingAddress() async throws {
        let checkoutResponse = [
            "paypalAccounts": [
                [
                    "nonce": "a-nonce",
                    "description": "A description",
                    "details": [
                        "email": "hello@world.com",
                        "payerInfo": [
                            "firstName": "Some",
                            "lastName": "Dude",
                            "phone": "867-5309",
                            "payerId": "FAKE-PAYER-ID",
                            "accountAddress": [
                                "recipientName": "Grace Hopper",
                                "street1": "1 Foo Ct",
                                "street2": "Apt Bar",
                                "city": "Fubar",
                                "state": "FU",
                                "postalCode": "42",
                                "country": "USA"
                            ],
                            "billingAddress": [
                                "recipientName": "Bar Foo",
                                "line1": "2 Foo Ct",
                                "line2": "Apt Foo",
                                "city": "Barfoo",
                                "state": "BF",
                                "postalCode": "24",
                                "countryCode": "ASU"
                            ]
                        ] as [String: Any]
                    ] as [String: Any]
                ] as [String: Any]
            ]
        ]

        mockAPIClient.cannedResponseBody = BTJSON(value: checkoutResponse as [String : AnyObject])

        let returnURL = URL(string: "bar://onetouch/v1/success?token=hermes_token")!

        let payPalRequest = BTPayPalVaultRequest()
        payPalClient.payPalRequest = payPalRequest

        let tokenizedPayPalAccount = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)

        let shippingAddress = tokenizedPayPalAccount.shippingAddress!
        XCTAssertEqual(shippingAddress.recipientName, "Grace Hopper")
        XCTAssertEqual(shippingAddress.streetAddress, "1 Foo Ct")
        XCTAssertEqual(shippingAddress.extendedAddress, "Apt Bar")
        XCTAssertEqual(shippingAddress.locality, "Fubar")
        XCTAssertEqual(shippingAddress.region, "FU")
        XCTAssertEqual(shippingAddress.postalCode, "42")
        XCTAssertEqual(shippingAddress.countryCodeAlpha2, "USA")
    }

    @MainActor
    func testTokenizedPayPalAccount_whenEmailAddressIsNestedInsidePayerInfoJSON_usesNestedEmailAddress() async throws {
        let checkoutResponse = [
            "paypalAccounts": [
                [
                    "nonce": "fake-nonce",
                    "details": [
                        "email": "not-hello@world.com",
                        "payerInfo": ["email": "hello@world.com"]
                    ] as [String: Any],
                ] as [String: Any]
            ]
        ]
        mockAPIClient.cannedResponseBody = BTJSON(value: checkoutResponse as [String : AnyObject])

        let returnURL = URL(string: "bar://onetouch/v1/success?token=hermes_token")!

        let payPalRequest = BTPayPalVaultRequest()
        payPalClient.payPalRequest = payPalRequest

        let tokenizedPayPalAccount = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)
        XCTAssertEqual(tokenizedPayPalAccount.email, "hello@world.com")
    }

    // MARK: - _meta parameter

    @MainActor
    func testMetadata_whenCheckoutBrowserSwitchIsSuccessful_isPOSTedToServer() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paypalAccounts": [
                [
                    "nonce": "a-nonce",
                    "type": "PayPalAccount"
                ]
            ]
        ])

        let returnURL = URL(string: "bar://onetouch/v1/success?token=hermes_token")!

        let payPalRequest = BTPayPalVaultRequest()
        payPalClient.payPalRequest = payPalRequest

        _ = try await payPalClient.handleReturn(returnURL, paymentType: .checkout)

        XCTAssertEqual(mockAPIClient.lastPOSTPath, "/v1/payment_methods/paypal_accounts")
        let lastPostParameters = mockAPIClient.lastPOSTParameters!
        let metaParameters = lastPostParameters["_meta"] as! [String:Any]
        XCTAssertEqual(metaParameters["source"] as? String, "paypal-browser")
        XCTAssertEqual(metaParameters["integration"] as? String, "custom")
        XCTAssertEqual(metaParameters["sessionId"] as? String, mockAPIClient.metadata.sessionID)
    }

    // MARK: - App Switch - canHandleReturnURL

    func testCanHandleReturnURL_whenHostIsURLScheme_returnsFalse() {
        let url = URL(string: "fake-scheme://success")!
        XCTAssertFalse(BTPayPalClient.canHandleReturnURL(url))
    }

    func testCanHandleReturnURL_whenPathIsInvalid_returnsFalse() {
        let url = URL(string: "https://mycoolwebsite.com/junkpath")!
        XCTAssertFalse(BTPayPalClient.canHandleReturnURL(url))
    }

    func testCanHandleReturnURL_whenSchemeIsHTTP_returnsFalse() {
        let url = URL(string: "http://mycoolwebsite.com/success")!
        XCTAssertFalse(BTPayPalClient.canHandleReturnURL(url))
    }

    func testCanHandleReturnURL_whenPathIsValidSuccess_returnsTrue() {
        let url = URL(string: "https://mycoolwebsite.com/braintree-payments/braintreeAppSwitchPayPal/success")!
        XCTAssertTrue(BTPayPalClient.canHandleReturnURL(url))
    }

    func testCanHandleReturnURL_whenPathIsValidCancel_returnsTrue() {
        let url = URL(string: "https://mycoolwebsite.com/braintree-payments/braintreeAppSwitchPayPal/cancel")!
        XCTAssertTrue(BTPayPalClient.canHandleReturnURL(url))
    }

    func testCanHandleReturnURL_whenPathIsValidWithQueryParameters_returnsTrue() {
        let url = URL(string: "https://mycoolwebsite.com/braintree-payments/braintreeAppSwitchPayPal/success?token=112233")!
        XCTAssertTrue(BTPayPalClient.canHandleReturnURL(url))
    }

    func testHandleReturnURL_whenURLIsValid_setsBTPayPalClientToNil() {
        BTPayPalClient.handleReturnURL(URL(string: "https://mycoolwebsite.com/braintree-payments/success")!)
        XCTAssertNil(BTPayPalClient.payPalClient)
    }
    
    // MARK: - App Switch - Tokenize

    func testTokenizeVaultAccount_whenPayPalAppApprovalURLPresent_attemptsAppSwitchWithParameters() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?ba_token=value1"
            ]
        ])

        let vaultRequest = BTPayPalVaultRequest(
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "fake@gmail.com"
        )

        let expectation = expectation(description: "app switch initiated")
        expectation.isInverted = true

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        XCTAssertTrue(fakeApplication.openURLWasCalled)

        let urlComponents = URLComponents(url: fakeApplication.lastOpenURL!, resolvingAgainstBaseURL: true)
        XCTAssertEqual(urlComponents?.host, "www.some-url.com")
        XCTAssertEqual(urlComponents?.path, "/some-path")

        XCTAssertEqual(urlComponents?.queryItems?[0].name, "ba_token")
        XCTAssertEqual(urlComponents?.queryItems?[0].value, "value1")
        XCTAssertEqual(urlComponents?.queryItems?[1].name, "source")
        XCTAssertEqual(urlComponents?.queryItems?[1].value, "braintree_sdk")
        XCTAssertEqual(urlComponents?.queryItems?[2].name, "switch_initiated_time")
        if let urlTimestamp = urlComponents?.queryItems?[2].value {
            XCTAssertNotNil(Int(urlTimestamp))
        } else {
            XCTFail("Expected integer value for query param `switch_initiated_time`")
        }
        XCTAssertEqual(urlComponents?.queryItems?[3].name, "flow_type")
        XCTAssertEqual(urlComponents?.queryItems?[3].value, "va")
        XCTAssertEqual(urlComponents?.queryItems?[4].name, "merchant")
        XCTAssertEqual(urlComponents?.queryItems?[4].value, "testMerchantId")
        XCTAssertEqual(urlComponents?.queryItems?[5].name, "funding_source")
        XCTAssertEqual(urlComponents?.queryItems?[5].value, "paypal")
    }

    func testTokenizeVaultAccount_whenPayPalAppApprovalURLMissingBAToken_returnsError() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?token=value1"
            ]
        ])

        let vaultRequest = BTPayPalVaultRequest(
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "fake@gmail.com"
        )

        let expectation = expectation(description: "completion block called")
        payPalClient.tokenize(vaultRequest) { nonce, error in
            XCTAssertNil(nonce)

            guard let error = error as NSError? else { XCTFail(); return }
            XCTAssertEqual(error.code, 12)
            XCTAssertEqual(error.localizedDescription, "Missing BA Token for PayPal App Switch.")
            XCTAssertEqual(error.domain, "com.braintreepayments.BTPayPalErrorDomain")
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)
    }

    func testTokenizeVaultAccount_whenOpenURLReturnsFalse_doesNotReturnAppSwitchFailedError() {
        let fakeApplication = FakeApplication()
        fakeApplication.cannedOpenURLSuccess = false
        payPalClient.application = fakeApplication

        let vaultRequest = BTPayPalVaultRequest(
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "fake@gmail.com"
        )

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?ba_token=value1"
            ]
        ])

        let expectation = expectation(description: "completion block called")

        payPalClient.tokenize(vaultRequest) { nonce, error in
            XCTAssertNil(nonce)

            guard let error = error as NSError? else { XCTFail(); return }
            XCTAssertNotEqual(error.code, BTPayPalError.appSwitchFailed.errorCode)
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)
    }
    
    @MainActor
    func testHandleReturn_whenURLIsCancel_returnsCancel() async {
        let request = BTPayPalVaultRequest(
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "sally@gmail.com"
        )
        let returnURL = URL(string: "https://www.merchant-app.com/merchant-path/cancel?ba_token=A_FAKE_BA_TOKEN&switch_initiated_time=1234567890")!

        payPalClient.payPalRequest = request
        payPalClient.didPayPalServerAttemptAppSwitch = true

        do {
            _ = try await payPalClient.handleReturn(returnURL, paymentType: .vault)
            XCTFail("Expected error to be thrown")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.canceled.errorCode)
            XCTAssertEqual(error.localizedDescription, BTPayPalError.canceled.errorDescription)
        }
    }
    
    func testTokenizeCheckoutAccount_whenPayPalAppApprovalURLPresent_attemptsAppSwitchWithParameters() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.some-url.com/some-path?token=value1",
                "launchPayPalApp": true
            ]
        ])

        let checkoutRequest = BTPayPalCheckoutRequest(
            amount: "10.00",
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "fake-pp@gmail.com"
        )

        let expectation = expectation(description: "app switch initiated")
        expectation.isInverted = true

        payPalClient.tokenize(checkoutRequest) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        XCTAssertTrue(fakeApplication.openURLWasCalled)

        let urlComponents = URLComponents(url: fakeApplication.lastOpenURL!, resolvingAgainstBaseURL: true)
        XCTAssertEqual(urlComponents?.host, "www.some-url.com")
        XCTAssertEqual(urlComponents?.path, "/some-path")

        XCTAssertEqual(urlComponents?.queryItems?[0].name, "token")
        XCTAssertEqual(urlComponents?.queryItems?[0].value, "value1")
        XCTAssertEqual(urlComponents?.queryItems?[1].name, "source")
        XCTAssertEqual(urlComponents?.queryItems?[1].value, "braintree_sdk")
        XCTAssertEqual(urlComponents?.queryItems?[2].name, "switch_initiated_time")
        if let urlTimestamp = urlComponents?.queryItems?[2].value {
            XCTAssertNotNil(urlTimestamp)
        } else {
            XCTFail("Expected integer value for query param `switch_initiated_time`")
        }
        XCTAssertEqual(urlComponents?.queryItems?[3].name, "flow_type")
        XCTAssertEqual(urlComponents?.queryItems?[3].value, "ecs")
        XCTAssertEqual(urlComponents?.queryItems?[4].name, "merchant")
        XCTAssertEqual(urlComponents?.queryItems?[4].value, "testMerchantId")
        XCTAssertEqual(urlComponents?.queryItems?[5].name, "funding_source")
        XCTAssertEqual(urlComponents?.queryItems?[5].value, "paypal")
    }
    
    func testTokenizeCheckoutAccount_withOfferCredit_whenPayPalAppApprovalURLPresent_attemptsAppSwitchWithParameters() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.some-url.com/some-path?token=value1",
                "launchPayPalApp": true
            ]
        ])

        let checkoutRequest = BTPayPalCheckoutRequest(
            amount: "10.00",
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "fake-pp@gmail.com",
            offerCredit: true
        )

        let expectation = expectation(description: "app switch initiated")
        expectation.isInverted = true

        payPalClient.tokenize(checkoutRequest) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        XCTAssertTrue(fakeApplication.openURLWasCalled)

        let urlComponents = URLComponents(url: fakeApplication.lastOpenURL!, resolvingAgainstBaseURL: true)
        XCTAssertEqual(urlComponents?.host, "www.some-url.com")
        XCTAssertEqual(urlComponents?.path, "/some-path")

        XCTAssertEqual(urlComponents?.queryItems?[0].name, "token")
        XCTAssertEqual(urlComponents?.queryItems?[0].value, "value1")
        XCTAssertEqual(urlComponents?.queryItems?[1].name, "source")
        XCTAssertEqual(urlComponents?.queryItems?[1].value, "braintree_sdk")
        XCTAssertEqual(urlComponents?.queryItems?[2].name, "switch_initiated_time")
        if let urlTimestamp = urlComponents?.queryItems?[2].value {
            XCTAssertNotNil(urlTimestamp)
        } else {
            XCTFail("Expected integer value for query param `switch_initiated_time`")
        }
        XCTAssertEqual(urlComponents?.queryItems?[3].name, "flow_type")
        XCTAssertEqual(urlComponents?.queryItems?[3].value, "ecs")
        XCTAssertEqual(urlComponents?.queryItems?[4].name, "merchant")
        XCTAssertEqual(urlComponents?.queryItems?[4].value, "testMerchantId")
        XCTAssertEqual(urlComponents?.queryItems?[5].name, "funding_source")
        XCTAssertEqual(urlComponents?.queryItems?[5].value, "credit")
    }
    
    func testTokenizeCheckoutAccount_withOfferPayLater_whenPayPalAppApprovalURLPresent_attemptsAppSwitchWithParameters() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.some-url.com/some-path?token=value1",
                "launchPayPalApp": true
            ]
        ])

        let checkoutRequest = BTPayPalCheckoutRequest(
            amount: "10.00",
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "fake-pp@gmail.com",
            offerPayLater: true
        )

        let expectation = expectation(description: "app switch initiated")
        expectation.isInverted = true

        payPalClient.tokenize(checkoutRequest) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 0.1)

        XCTAssertTrue(fakeApplication.openURLWasCalled)

        let urlComponents = URLComponents(url: fakeApplication.lastOpenURL!, resolvingAgainstBaseURL: true)
        XCTAssertEqual(urlComponents?.host, "www.some-url.com")
        XCTAssertEqual(urlComponents?.path, "/some-path")

        XCTAssertEqual(urlComponents?.queryItems?[0].name, "token")
        XCTAssertEqual(urlComponents?.queryItems?[0].value, "value1")
        XCTAssertEqual(urlComponents?.queryItems?[1].name, "source")
        XCTAssertEqual(urlComponents?.queryItems?[1].value, "braintree_sdk")
        XCTAssertEqual(urlComponents?.queryItems?[2].name, "switch_initiated_time")
        if let urlTimestamp = urlComponents?.queryItems?[2].value {
            XCTAssertNotNil(urlTimestamp)
        } else {
            XCTFail("Expected integer value for query param `switch_initiated_time`")
        }
        XCTAssertEqual(urlComponents?.queryItems?[3].name, "flow_type")
        XCTAssertEqual(urlComponents?.queryItems?[3].value, "ecs")
        XCTAssertEqual(urlComponents?.queryItems?[4].name, "merchant")
        XCTAssertEqual(urlComponents?.queryItems?[4].value, "testMerchantId")
        XCTAssertEqual(urlComponents?.queryItems?[5].name, "funding_source")
        XCTAssertEqual(urlComponents?.queryItems?[5].value, "paylater")
    }
    
    func testTokenizeCheckoutAccount_whenPayPalAppApprovalURLMissingECToken_returnsError() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication
        
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.some-url.com/some-path",
                "launchPayPalApp": true
            ]
        ])
        
        let checkoutRequest = BTPayPalCheckoutRequest(
            amount: "10.00",
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "fake-pp@gmail.com"
        )
        
        let expectation = expectation(description: "completion block called")
        payPalClient.tokenize(checkoutRequest) { nonce, error in
            XCTAssertNil(nonce)
            
            guard let error = error as NSError? else { XCTFail(); return }
            XCTAssertEqual(error.code, 14)
            XCTAssertEqual(error.localizedDescription, "Missing EC Token for PayPal App Switch.")
            XCTAssertEqual(error.domain, "com.braintreepayments.BTPayPalErrorDomain")
            expectation.fulfill()
        }
        
        waitForExpectations(timeout: 1)
    }

    @MainActor
    func testHandleReturn_whenURLIsUnknown_returnsError() async {
        let request = BTPayPalVaultRequest(
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "sally@gmail.com"
        )
        let returnURL = URL(string: "https://www.merchant-app.com/merchant-path/garbage-url")!

        payPalClient.payPalRequest = request

        do {
            _ = try await payPalClient.handleReturn(returnURL, paymentType: .vault)
            XCTFail("Expected error to be thrown")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.invalidURLAction.errorCode)
            XCTAssertEqual(error.localizedDescription, BTPayPalError.invalidURLAction.errorDescription)
        }
    }

    @MainActor
    func testHandleReturn_whenURLIsSuccess_returnsTokenization() async throws {
        let request = BTPayPalVaultRequest(
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "sally@gmail.com"
        )
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paypalAccounts":
                [
                    [
                        "description": "jane.doe@example.com",
                        "details": [
                            "email": "jane.doe@example.com",
                        ],
                        "nonce": "a-nonce",
                        "type": "PayPalAccount",
                    ] as [String: Any]
                ]
        ])

        let returnURL = URL(string: "https://www.merchant-app.com/merchant-path/success?token=A_FAKE_EC_TOKEN&ba_token=A_FAKE_BA_TOKEN&switch_initiated_time=1234567890.1234")

        payPalClient.payPalRequest = request
        payPalClient.didPayPalServerAttemptAppSwitch = true

        let nonce = try await payPalClient.handleReturn(returnURL, paymentType: .vault)
        XCTAssertEqual(nonce.nonce, "a-nonce")
    }

    func testHandleReturnURL_whenReturnURLIsInvalid_returnsError() {
        let expectation = expectation(description: "completion block called")
        payPalClient.appSwitchCompletion = { nonce, error in
            guard let error = error as NSError? else { XCTFail(); return }
            XCTAssertNil(nonce)
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.appSwitchReturnURLPathInvalid.errorCode)
            XCTAssertEqual(error.localizedDescription, "The App Switch return URL did not contain the cancel or success path.")
            expectation.fulfill()
        }

        payPalClient.handleReturnURL(URL(string: "https://merchant-app.com/merchant-path/garbage")!)
        waitForExpectations(timeout: 1)
    }

    func testTokenize_whenPayPalAppSwitchEnabled_sendsAppSwitchParameters() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication

        let vaultRequest = BTPayPalVaultRequest(
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "fake@gmail.com"
        )

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?token=value1"
            ]
        ])

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertEqual("v1/paypal_hermes/setup_billing_agreement", mockAPIClient.lastPOSTPath)
        guard let lastPostParameters = mockAPIClient.lastPOSTParameters else { XCTFail(); return }

        XCTAssertEqual(lastPostParameters["launch_paypal_app"] as? Bool, true)
        XCTAssertTrue((lastPostParameters["os_version"] as! String).matches("\\d+\\.\\d+"))
        XCTAssertTrue((lastPostParameters["os_type"] as! String).matches("iOS|iPadOS"))
        XCTAssertEqual(lastPostParameters["merchant_app_return_url"] as? String, "https://www.paypal.com/braintreeAppSwitchPayPal")
    }

    func testTokenize_whenCanOpenURLReturnsFalse_stillSendsAppSwitchParameters() {
        let fakeApplication = FakeApplication()
        fakeApplication.cannedCanOpenURL = false
        payPalClient.application = fakeApplication

        let vaultRequest = BTPayPalVaultRequest(
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "fake@gmail.com"
        )

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?token=value1"
            ]
        ])

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertEqual("v1/paypal_hermes/setup_billing_agreement", mockAPIClient.lastPOSTPath)
        guard let lastPostParameters = mockAPIClient.lastPOSTParameters else { XCTFail(); return }

        XCTAssertEqual(lastPostParameters["launch_paypal_app"] as? Bool, true)
        XCTAssertTrue((lastPostParameters["os_version"] as! String).matches("\\d+\\.\\d+"))
        XCTAssertTrue((lastPostParameters["os_type"] as! String).matches("iOS|iPadOS"))
        XCTAssertEqual(lastPostParameters["merchant_app_return_url"] as? String, "https://www.paypal.com/braintreeAppSwitchPayPal")
    }

    func testApplicationDidBecomeActive_whenAppSwitchInProgress_sendsHostDidBecomeActiveAndResetsHasOpenedURL() {
        payPalClient.hasOpenedURL = true

        payPalClient.applicationDidBecomeActive(notification: Notification(name: UIApplication.didBecomeActiveNotification))

        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.appSwitchHostDidBecomeActive))
        XCTAssertFalse(payPalClient.hasOpenedURL)
    }

    func testApplicationDidBecomeActive_whenNoAppSwitchInProgress_doesNotSendHostDidBecomeActive() {
        payPalClient.hasOpenedURL = false

        payPalClient.applicationDidBecomeActive(notification: Notification(name: UIApplication.didBecomeActiveNotification))

        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.appSwitchHostDidBecomeActive))
    }

    func testInvokedOpenURLSuccessfully_whenSuccess_sendsAppSwitchSucceededWithAppSwitchURL() {
        let eventName = BTPayPalAnalytics.appSwitchSucceeded
        let fakeURL = URL(string: "some-url")!
        payPalClient.invokedOpenURLSuccessfully(true, url: fakeURL) { _ in }

        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents.last!, eventName)
        XCTAssertEqual(mockAPIClient.postedAppSwitchURL[eventName], fakeURL.absoluteString)
    }

    func testInvokedOpenURLSuccessfully_whenFailure_sendsAppSwitchFailedWithAppSwitchURL() {
        let eventName = BTPayPalAnalytics.appSwitchFailed
        let fakeURL = URL(string: "some-url")!
        payPalClient.invokedOpenURLSuccessfully(false, url: fakeURL) { _ in }

        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents.first!, eventName)
        XCTAssertEqual(mockAPIClient.postedAppSwitchURL[eventName], fakeURL.absoluteString)
    }
    
    func testInvokedOpenURLSuccessfully_whenFailure_returnsNotOpenedWithRedirectURLAndResetsHasOpenedURL() {
        let fakeURL = URL(string: "https://www.some-url.com/some-path?ba_token=value1")!
        payPalClient.hasOpenedURL = true

        var receivedResult: Result<PayPalAppSwitchResult, Error>?
        payPalClient.invokedOpenURLSuccessfully(false, url: fakeURL) { result in
            receivedResult = result
        }

        guard case .success(.notOpened(let redirectURL)) = receivedResult else {
            XCTFail("Expected .notOpened result")
            return
        }
        XCTAssertEqual(redirectURL, fakeURL)
        XCTAssertFalse(payPalClient.hasOpenedURL)
        XCTAssertNil(BTPayPalClient.payPalClient)
    }

    func testInvokedOpenURLSuccessfully_whenSuccess_registersForAppSwitchReturnWithoutCompleting() {
        let fakeURL = URL(string: "https://www.some-url.com/some-path?ba_token=value1")!
        BTPayPalClient.payPalClient = nil

        var didComplete = false
        payPalClient.invokedOpenURLSuccessfully(true, url: fakeURL) { _ in
            didComplete = true
        }

        XCTAssertFalse(didComplete)
        XCTAssertTrue(BTPayPalClient.payPalClient === payPalClient)
    }

    func testTokenize_calledMultipleTimes_onlyCallsOpenOnce() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?ba_token=value1"
            ]
        ])

        let vaultRequest = BTPayPalVaultRequest(enablePayPalAppSwitch: true)

        let returnURL = URL(string: "https://www.merchant-app.com/merchant-path/success?ba_token=A_FAKE_BA_TOKEN&switch_initiated_time=1234567890")!

        let expectation = expectation(description: "tokenize started")
        expectation.isInverted = true

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        XCTAssertTrue(self.payPalClient.hasOpenedURL)

        payPalClient.tokenize(vaultRequest) { _, _ in }

        payPalClient.handleReturnURL(returnURL)

        XCTAssertFalse(self.payPalClient.hasOpenedURL)
        XCTAssertEqual(fakeApplication.openCallCount, 1)
    }
    
    func testTokenize_whenAppSwitchAttempted_usesUniversalLinksOnlyOption() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?ba_token=value1"
            ]
        ])

        let vaultRequest = BTPayPalVaultRequest(enablePayPalAppSwitch: true)

        let expectation = expectation(description: "tokenize started")
        expectation.isInverted = true

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1)

        XCTAssertTrue(fakeApplication.openURLWasCalled)
        XCTAssertNotNil(fakeApplication.lastOpenOptions)
        XCTAssertEqual(fakeApplication.lastOpenOptions?[.universalLinksOnly] as? NSNumber, true as NSNumber)
    }
    
    func testTokenize_whenAppSwitchFails_fallsBackToWebAuthenticationSessionWithAnalytics() {
        let fakeApplication = FakeApplication()
        fakeApplication.cannedOpenURLSuccess = false
        payPalClient.application = fakeApplication

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?ba_token=value1"
            ]
        ])

        let vaultRequest = BTPayPalVaultRequest(enablePayPalAppSwitch: true)

        let expectation = expectation(description: "Tokenize completed")

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertEqual(fakeApplication.openCallCount, 1)
        XCTAssertEqual(fakeApplication.lastOpenOptions?[.universalLinksOnly] as? NSNumber, true as NSNumber)

        XCTAssertEqual(payPalClient.approvalURL?.host, "www.some-url.com")
        XCTAssertEqual(payPalClient.approvalURL?.path, "/some-path")
        XCTAssertFalse(payPalClient.hasOpenedURL)

        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.appSwitchFailed))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.webAuthenticationSessionStarted))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.browserPresentationStarted))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.browserPresentationSucceeded))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.webAuthenticationSessionSucceeded))
        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.webAuthenticationSessionFailed))

        let events = mockAPIClient.postedAnalyticsEvents
        guard
            let appSwitchFailedIndex = events.firstIndex(of: BTPayPalAnalytics.appSwitchFailed),
            let webSessionStartedIndex = events.firstIndex(of: BTPayPalAnalytics.webAuthenticationSessionStarted),
            let browserPresentationStartedIndex = events.firstIndex(of: BTPayPalAnalytics.browserPresentationStarted)
        else { XCTFail(); return }
        XCTAssertLessThan(appSwitchFailedIndex, webSessionStartedIndex)
        XCTAssertLessThan(webSessionStartedIndex, browserPresentationStartedIndex)
        XCTAssertEqual(
            mockAPIClient.postedAppSwitchURL[BTPayPalAnalytics.webAuthenticationSessionStarted],
            payPalClient.approvalURL?.absoluteString
        )
    }

    func testTokenize_whenAppSwitchFails_doesNotRegisterForAppSwitchReturn() {
        let fakeApplication = FakeApplication()
        fakeApplication.cannedOpenURLSuccess = false
        payPalClient.application = fakeApplication
        BTPayPalClient.payPalClient = nil

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?ba_token=value1"
            ]
        ])

        let vaultRequest = BTPayPalVaultRequest(enablePayPalAppSwitch: true)

        let expectation = expectation(description: "Tokenize completed")

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertNil(BTPayPalClient.payPalClient)
    }

    func testTokenize_whenAppSwitchFailsAndWebSessionReturnsCancelURL_returnsCanceledError() {
        let fakeApplication = FakeApplication()
        fakeApplication.cannedOpenURLSuccess = false
        payPalClient.application = fakeApplication

        mockWebAuthenticationSession.cannedResponseURL = URL(
            string: "sdk.ios.braintree://onetouch/v1/cancel?ba_token=value1"
        )

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?ba_token=value1"
            ]
        ])

        let vaultRequest = BTPayPalVaultRequest(enablePayPalAppSwitch: true)

        let expectation = expectation(description: "Tokenize completed")

        payPalClient.tokenize(vaultRequest) { nonce, error in
            XCTAssertNil(nonce)

            guard let error = error as NSError? else { XCTFail(); return }
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.canceled.errorCode)
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.appSwitchFailed))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.browserLoginCanceled))
    }

    func testTokenize_whenAppSwitchFailsAndWebSessionNotPresented_sendsWebAuthenticationSessionFailed() {
        let fakeApplication = FakeApplication()
        fakeApplication.cannedOpenURLSuccess = false
        payPalClient.application = fakeApplication
        mockWebAuthenticationSession.cannedSessionDidDisplay = false

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?ba_token=value1"
            ]
        ])

        let vaultRequest = BTPayPalVaultRequest(enablePayPalAppSwitch: true)

        let expectation = expectation(description: "Tokenize completed")

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.webAuthenticationSessionStarted))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.webAuthenticationSessionFailed))
        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.webAuthenticationSessionSucceeded))
    }

    func testTokenize_whenServerReturnsWebBrowserURL_doesNotSendWebAuthenticationSessionEvents() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": ["redirectUrl": "https://www.some-url.com/some-path?token=value1"]
        ])

        let checkoutRequest = BTPayPalCheckoutRequest(amount: "1")

        let expectation = expectation(description: "Tokenize completed")

        payPalClient.tokenize(checkoutRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.browserPresentationStarted))
        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.webAuthenticationSessionStarted))
        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.webAuthenticationSessionSucceeded))
        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.webAuthenticationSessionFailed))
    }

    func testTokenizeCheckout_whenAppSwitchFails_fallsBackToWebAuthenticationSessionWithAnalytics() {
        let fakeApplication = FakeApplication()
        fakeApplication.cannedOpenURLSuccess = false
        payPalClient.application = fakeApplication

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paymentResource": [
                "redirectUrl": "https://www.some-url.com/some-path?token=value1",
                "launchPayPalApp": true
            ]
        ])

        let checkoutRequest = BTPayPalCheckoutRequest(
            amount: "10.00",
            enablePayPalAppSwitch: true,
            userAuthenticationEmail: "fake-pp@gmail.com"
        )

        let expectation = expectation(description: "Tokenize completed")

        payPalClient.tokenize(checkoutRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertEqual(fakeApplication.openCallCount, 1)
        XCTAssertEqual(payPalClient.approvalURL?.host, "www.some-url.com")

        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.appSwitchFailed))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.webAuthenticationSessionStarted))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.browserPresentationStarted))
    }
    
    // MARK: - App Switch end-to-end and fallback (DTINAPPXO-5385)

    /// Canned body for every POST: the App Switch approval URL (Hermes) and the tokenized account (`paypal_accounts`)
    private var appSwitchVaultResponseWithAccount: BTJSON {
        BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?ba_token=BA-1"
            ],
            "paypalAccounts": [
                ["nonce": "a-nonce", "type": "PayPalAccount"]
            ]
        ] as [String: Any])
    }

    private var appSwitchReturnSuccessURL: URL {
        URL(string: "https://www.paypal.com/braintreeAppSwitchPayPal/success?ba_token=BA-1&switch_initiated_time=1")!
    }

    func testTokenize_whenPayPalAppOpensAndReturnsSuccess_completesWithNonce() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication
        mockAPIClient.cannedResponseBody = appSwitchVaultResponseWithAccount

        let appOpened = expectation(description: "PayPal app opened")
        fakeApplication.onOpenURL = { appOpened.fulfill() }

        let tokenizeCompleted = expectation(description: "tokenize completes")
        payPalClient.tokenize(BTPayPalVaultRequest(enablePayPalAppSwitch: true)) { nonce, error in
            XCTAssertNil(error)
            XCTAssertEqual(nonce?.nonce, "a-nonce")
            tokenizeCompleted.fulfill()
        }

        wait(for: [appOpened], timeout: 2)
        payPalClient.handleReturnURL(appSwitchReturnSuccessURL)
        wait(for: [tokenizeCompleted], timeout: 2)

        XCTAssertEqual(fakeApplication.openCallCount, 1)
        XCTAssertEqual(mockAPIClient.lastPOSTPath, "/v1/payment_methods/paypal_accounts")
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.appSwitchSucceeded))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.tokenizeSucceeded))
        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.browserPresentationStarted))
    }

    func testTokenize_whenPayPalAppOpensAndTokenizationFails_completesWithError() {
        let fakeApplication = FakeApplication()
        payPalClient.application = fakeApplication
        // No `paypalAccounts` in the canned body, so tokenization on return cannot create a nonce
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "agreementSetup": [
                "paypalAppApprovalUrl": "https://www.some-url.com/some-path?ba_token=BA-1"
            ]
        ])

        let appOpened = expectation(description: "PayPal app opened")
        fakeApplication.onOpenURL = { appOpened.fulfill() }

        let tokenizeCompleted = expectation(description: "tokenize completes")
        payPalClient.tokenize(BTPayPalVaultRequest(enablePayPalAppSwitch: true)) { nonce, error in
            XCTAssertNil(nonce)
            guard let error = error as NSError? else { XCTFail("Expected an error"); return }
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.failedToCreateNonce.errorCode)
            tokenizeCompleted.fulfill()
        }

        wait(for: [appOpened], timeout: 2)
        payPalClient.handleReturnURL(appSwitchReturnSuccessURL)
        wait(for: [tokenizeCompleted], timeout: 2)
    }

    func testTokenize_whenAppSwitchFailsAndWebSessionReturnsSuccessURL_completesWithNonce() {
        let fakeApplication = FakeApplication()
        fakeApplication.cannedOpenURLSuccess = false
        payPalClient.application = fakeApplication
        mockAPIClient.cannedResponseBody = appSwitchVaultResponseWithAccount
        mockWebAuthenticationSession.cannedResponseURL = URL(string: "sdk.ios.braintree://onetouch/v1/success?ba_token=BA-1")

        let tokenizeCompleted = expectation(description: "tokenize completes")
        payPalClient.tokenize(BTPayPalVaultRequest(enablePayPalAppSwitch: true)) { nonce, error in
            XCTAssertNil(error)
            XCTAssertEqual(nonce?.nonce, "a-nonce")
            tokenizeCompleted.fulfill()
        }

        wait(for: [tokenizeCompleted], timeout: 2)

        XCTAssertEqual(fakeApplication.openCallCount, 1)
        XCTAssertEqual(mockAPIClient.lastPOSTPath, "/v1/payment_methods/paypal_accounts")
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.appSwitchFailed))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.webAuthenticationSessionStarted))
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.tokenizeSucceeded))
    }

    func testTokenize_whenAppSwitchFails_keepsDidPayPalServerAttemptAppSwitchTrueDuringFallback() {
        let fakeApplication = FakeApplication()
        fakeApplication.cannedOpenURLSuccess = false
        payPalClient.application = fakeApplication
        mockAPIClient.cannedResponseBody = appSwitchVaultResponseWithAccount

        let tokenizeCompleted = expectation(description: "tokenize completes")
        payPalClient.tokenize(BTPayPalVaultRequest(enablePayPalAppSwitch: true)) { _, _ in
            tokenizeCompleted.fulfill()
        }

        wait(for: [tokenizeCompleted], timeout: 2)

        let attemptedAppSwitch = mockAPIClient.postedDidPayPalServerAttemptAppSwitchByEvent
        XCTAssertEqual(attemptedAppSwitch[BTPayPalAnalytics.webAuthenticationSessionStarted], true)
        XCTAssertEqual(attemptedAppSwitch[BTPayPalAnalytics.browserPresentationStarted], true)
        XCTAssertEqual(attemptedAppSwitch[BTPayPalAnalytics.browserPresentationSucceeded], true)
    }

    func testTokenize_whenAppSwitchFails_webSessionURLKeepsSDKQueryParameters() {
        let fakeApplication = FakeApplication()
        fakeApplication.cannedOpenURLSuccess = false
        payPalClient.application = fakeApplication
        mockAPIClient.cannedResponseBody = appSwitchVaultResponseWithAccount

        let tokenizeCompleted = expectation(description: "tokenize completes")
        payPalClient.tokenize(BTPayPalVaultRequest(enablePayPalAppSwitch: true)) { _, _ in
            tokenizeCompleted.fulfill()
        }

        wait(for: [tokenizeCompleted], timeout: 2)

        guard let webSessionURL = payPalClient.approvalURL else { XCTFail("Expected a web session URL"); return }
        XCTAssertEqual(webSessionURL, fakeApplication.lastOpenURL)

        let components = URLComponents(url: webSessionURL, resolvingAgainstBaseURL: false)
        XCTAssertEqual(components?.host, "www.some-url.com")
        XCTAssertEqual(components?.path, "/some-path")

        let queryItems = Dictionary(
            uniqueKeysWithValues: (components?.queryItems ?? []).map { ($0.name, $0.value) }
        )
        XCTAssertEqual(queryItems["ba_token"], "BA-1")
        XCTAssertEqual(queryItems["source"], "braintree_sdk")
        XCTAssertEqual(queryItems["flow_type"], "va")
        XCTAssertEqual(queryItems["merchant"], "testMerchantId")
        XCTAssertEqual(queryItems["funding_source"], "paypal")
        XCTAssertNotNil(queryItems["switch_initiated_time"] ?? nil)
    }

    func testTokenize_afterAppSwitchFallback_canOpenPayPalAppAgain() {
        let fakeApplication = FakeApplication()
        fakeApplication.cannedOpenURLSuccess = false
        payPalClient.application = fakeApplication
        mockAPIClient.cannedResponseBody = appSwitchVaultResponseWithAccount

        let firstTokenizeCompleted = expectation(description: "first tokenize completes")
        payPalClient.tokenize(BTPayPalVaultRequest(enablePayPalAppSwitch: true)) { _, _ in
            firstTokenizeCompleted.fulfill()
        }
        wait(for: [firstTokenizeCompleted], timeout: 2)
        XCTAssertFalse(payPalClient.hasOpenedURL)

        let secondTokenizeCompleted = expectation(description: "second tokenize completes")
        payPalClient.tokenize(BTPayPalVaultRequest(enablePayPalAppSwitch: true)) { _, _ in
            secondTokenizeCompleted.fulfill()
        }
        wait(for: [secondTokenizeCompleted], timeout: 2)

        XCTAssertEqual(fakeApplication.openCallCount, 2)
        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.tokenizeDuplicateRequest))
    }

    // MARK: - Analytics

    func testAPIClientMetadata_hasIntegrationSetToCustom() {
        let payPalClient = BTPayPalClient(authorization: authorization)

        XCTAssertEqual(payPalClient.apiClient.metadata.integration, BTClientMetadataIntegration.custom)
    }

    @MainActor
    func testHandleBrowserSwitchReturn_vault_whenCreditFinancingNotReturned_shouldNotSendCreditAcceptedAnalyticsEvent() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "paypalAccounts":
                [
                    [
                        "description": "jane.doe@example.com",
                        "details": [
                            "email": "jane.doe@example.com",
                        ],
                        "nonce": "a-nonce",
                        "type": "PayPalAccount",
                    ] as [String: Any]
                ]
        ])
        payPalClient.payPalRequest = BTPayPalVaultRequest()

        let returnURL = URL(string: "bar://onetouch/v1/success?token=hermes_token")!
        _ = try await payPalClient.handleReturn(returnURL, paymentType: .vault)

        XCTAssertFalse(mockAPIClient.postedAnalyticsEvents.contains("ios.paypal-ba.credit.accepted"))
    }

    func testTokenize_whenVaultRequest_setsVaultAnalyticsTags() {
        let vaultRequest = BTPayPalVaultRequest()

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertTrue(mockAPIClient.postedIsVaultRequest)
        XCTAssertEqual(mockAPIClient.postedContextType, "BA-TOKEN")
        XCTAssertEqual(mockAPIClient.postedFundingSource, "paypal")
        XCTAssertFalse(mockAPIClient.postedShouldRequestBillingAgreement)
        XCTAssertNil(mockAPIClient.postedRecurringBillingPlanType)
    }
    
    func testTokenize_whenVaultCreditRequest_setsVaultAnalyticsTags() {
        let vaultRequest = BTPayPalVaultRequest(offerCredit: true)

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertTrue(mockAPIClient.postedIsVaultRequest)
        XCTAssertEqual(mockAPIClient.postedContextType, "BA-TOKEN")
        XCTAssertEqual(mockAPIClient.postedFundingSource, "credit")
        XCTAssertFalse(mockAPIClient.postedShouldRequestBillingAgreement)
        XCTAssertNil(mockAPIClient.postedRecurringBillingPlanType)
    }

    func testTokenize_whenCheckoutRequest_setsVaultAnalyticsTags() {
        let checkoutRequest = BTPayPalCheckoutRequest(amount: "2.00")

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(checkoutRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertFalse(mockAPIClient.postedIsVaultRequest)
        XCTAssertEqual(mockAPIClient.postedContextType, "EC-TOKEN")
        XCTAssertEqual(mockAPIClient.postedFundingSource, "paypal")
        XCTAssertFalse(mockAPIClient.postedShouldRequestBillingAgreement)
        XCTAssertNil(mockAPIClient.postedRecurringBillingPlanType)
    }
    
    func testTokenize_whenCheckoutCreditRequest_setsCorrectAnalyticsTags() {
        let checkoutRequest = BTPayPalCheckoutRequest(amount: "2.00", offerCredit: true)

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(checkoutRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertFalse(mockAPIClient.postedIsVaultRequest)
        XCTAssertEqual(mockAPIClient.postedContextType, "EC-TOKEN")
        XCTAssertEqual(mockAPIClient.postedFundingSource, "credit")
        XCTAssertFalse(mockAPIClient.postedShouldRequestBillingAgreement)
        XCTAssertNil(mockAPIClient.postedRecurringBillingPlanType)
    }
    
    func testTokenize_whenCheckoutPayLaterRequest_setsCorrectAnalyticsTags() {
        let checkoutRequest = BTPayPalCheckoutRequest(amount: "2.00", offerPayLater: true)

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(checkoutRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertFalse(mockAPIClient.postedIsVaultRequest)
        XCTAssertEqual(mockAPIClient.postedContextType, "EC-TOKEN")
        XCTAssertEqual(mockAPIClient.postedFundingSource, "paylater")
        XCTAssertFalse(mockAPIClient.postedShouldRequestBillingAgreement)
        XCTAssertNil(mockAPIClient.postedRecurringBillingPlanType)
    }
    
    func testTokenize_whenCheckoutRequestBillingAgreementTrue_setsBillingWithPurchaseAnalytics() async {
        let checkoutRequest = BTPayPalCheckoutRequest(amount: "2.00", recurringBillingPlanType: .subscription, requestBillingAgreement: true)

        let _ = try? await payPalClient.tokenize(checkoutRequest)

        XCTAssertFalse(mockAPIClient.postedIsVaultRequest)
        XCTAssertEqual(mockAPIClient.postedContextType, "EC-TOKEN")
        XCTAssertEqual(mockAPIClient.postedFundingSource, "paypal")
        XCTAssertTrue(mockAPIClient.postedShouldRequestBillingAgreement)
        XCTAssertEqual(mockAPIClient.postedRecurringBillingPlanType, "SUBSCRIPTION")
    }
    
    func testTokenize_whenShopperSessionIDSetOnRequest_includesInAnalytics() {
        let checkoutRequest = BTPayPalCheckoutRequest(amount: "2.00")
        checkoutRequest.shopperSessionID = "fake-shopper-session-id"

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(checkoutRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertEqual(mockAPIClient.postedShopperSessionID, "fake-shopper-session-id")
    }
    
    func testTokenize_whenSuccess_sendsApplicationStateInAnalytics() {
        let vaultRequest = BTPayPalVaultRequest()

        let expectation = expectation(description: "Tokenize started")

        payPalClient.tokenize(vaultRequest) { _, _ in
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 1)

        XCTAssertEqual(mockAPIClient.postedApplicationState, "active")
    }
    
    // MARK: - fallbackURLScheme Tests
    
    func testInit_withFallbackURLScheme_storesFallbackURLScheme() {
        let client = BTPayPalClient(
            authorization: "test-authorization",
            universalLink: URL(string: "https://example.com")!,
            fallbackURLScheme: "myapp"
        )
        
        // Verify initialization doesn't crash and client is created
        XCTAssertNotNil(client)
    }
    
    func testInit_withoutFallbackURLScheme_initializesSuccessfully() {
        let client = BTPayPalClient(
            authorization: "test-authorization",
            universalLink: URL(string: "https://example.com")!
        )
        
        // Verify initialization doesn't crash and client is created
        XCTAssertNotNil(client)
    }
    
    func testCanHandleReturnURL_withFallbackURLScheme_acceptsCustomSchemeURL() {
        let client = BTPayPalClient(
            authorization: "test-authorization",
            universalLink: URL(string: "https://example.com")!,
            fallbackURLScheme: "myapp"
        )
        BTPayPalClient.payPalClient = client
        
        let url = URL(string: "myapp://braintree-payments/braintreeAppSwitchPayPal/success?token=test")!
        XCTAssertTrue(BTPayPalClient.canHandleReturnURL(url))
        
        BTPayPalClient.payPalClient = nil
    }
    
    func testCanHandleReturnURL_withHTTPSScheme_acceptsUniversalLink() {
        let client = BTPayPalClient(
            authorization: "test-authorization",
            universalLink: URL(string: "https://example.com")!,
            fallbackURLScheme: "myapp"
        )
        BTPayPalClient.payPalClient = client
        
        let url = URL(string: "https://example.com/braintreeAppSwitchPayPal/success?token=test")!
        XCTAssertTrue(BTPayPalClient.canHandleReturnURL(url))
        
        BTPayPalClient.payPalClient = nil
    }
    
    func testCanHandleReturnURL_withoutFallbackURLScheme_rejectsCustomSchemeURL() {
        let client = BTPayPalClient(
            authorization: "test-authorization",
            universalLink: URL(string: "https://example.com")!
        )
        BTPayPalClient.payPalClient = client
        
        let url = URL(string: "myapp://braintree-payments/braintreeAppSwitchPayPal/success?token=test")!
        XCTAssertFalse(BTPayPalClient.canHandleReturnURL(url))

        BTPayPalClient.payPalClient = nil
    }

    // MARK: - handleReturn Background Task

    /// The tokenization POST issued on return from PayPal is wrapped in a background task assertion so the
    /// request can finish if the user backgrounds the app immediately after approving. These tests cover the
    /// lifecycle of that assertion: that it is requested before the request goes out, and always released.

    private var successReturnURL: URL {
        URL(string: "bar://onetouch/v1/success?token=hermes_token")!
    }

    private var grantedTaskID: UIBackgroundTaskIdentifier {
        UIBackgroundTaskIdentifier(rawValue: 42)
    }

    /// `handleReturn` returns early unless a request is set, so tests that need to reach the POST must seed one.
    private func makeMockBackgroundTaskManager(grantingTaskID: Bool = true) -> MockBackgroundTaskManager {
        let manager = MockBackgroundTaskManager()
        if grantingTaskID {
            manager.taskIDsToReturn = [grantedTaskID]
        }
        payPalClient.backgroundTaskManager = manager
        payPalClient.payPalRequest = BTPayPalVaultRequest()
        return manager
    }

    @MainActor
    func testHandleReturn_beginsBackgroundTaskWithExpectedName() async throws {
        let manager = makeMockBackgroundTaskManager()
        mockAPIClient.cannedResponseBody = BTJSON(value: ["paypalAccounts": [["nonce": "a-nonce", "type": "PayPalAccount"]]])

        _ = try await payPalClient.handleReturn(successReturnURL, paymentType: .checkout)

        XCTAssertTrue(manager.didBeginBackgroundTask)
        XCTAssertEqual(manager.lastTaskName, "BTPayPalHandleReturnTokenize")
    }

    @MainActor
    func testHandleReturn_whenTokenizationSucceeds_endsBackgroundTask() async throws {
        let manager = makeMockBackgroundTaskManager()
        mockAPIClient.cannedResponseBody = BTJSON(value: ["paypalAccounts": [["nonce": "a-nonce", "type": "PayPalAccount"]]])

        let nonce = try await payPalClient.handleReturn(successReturnURL, paymentType: .checkout)

        XCTAssertEqual(nonce.nonce, "a-nonce")
        XCTAssertEqual(manager.endedTaskID, grantedTaskID)
        XCTAssertEqual(manager.endCallCount, 1)
        XCTAssertTrue(manager.didEndBackgroundTask)
    }

    /// Regression test: the POST is `try await`, so without a `defer` the assertion leaks on every failed
    /// tokenization.
    @MainActor
    func testHandleReturn_whenTokenizationRequestThrows_endsBackgroundTask() async {
        let manager = makeMockBackgroundTaskManager()
        mockAPIClient.cannedResponseError = NSError(domain: "fake-domain", code: 1)

        do {
            _ = try await payPalClient.handleReturn(successReturnURL, paymentType: .checkout)
            XCTFail("Expected error to be thrown")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, "fake-domain")
            XCTAssertEqual(manager.endedTaskID, grantedTaskID)
            XCTAssertEqual(manager.endCallCount, 1)
            XCTAssertTrue(manager.didEndBackgroundTask)
        }

        // The underlying error is reported to FPTI rather than thrown silently.
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.tokenizeFailed))
        XCTAssertEqual(mockAPIClient.postedErrorDescription, NSError(domain: "fake-domain", code: 1).localizedDescription)
    }

    @MainActor
    func testHandleReturn_whenNonceCannotBeCreated_endsBackgroundTask() async {
        let manager = makeMockBackgroundTaskManager()
        mockAPIClient.cannedResponseBody = BTJSON(value: ["unexpected": "payload"])

        do {
            _ = try await payPalClient.handleReturn(successReturnURL, paymentType: .checkout)
            XCTFail("Expected error to be thrown")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.failedToCreateNonce.errorCode)
            XCTAssertEqual(manager.endCallCount, 1)
        }
    }

    @MainActor
    func testHandleReturn_whileTokenizationRequestIsInFlight_keepsBackgroundTaskActive() async throws {
        let manager = makeMockBackgroundTaskManager()
        mockAPIClient.cannedResponseBody = BTJSON(value: ["paypalAccounts": [["nonce": "a-nonce", "type": "PayPalAccount"]]])
        mockAPIClient.shouldSuspendPOST = true

        let tokenization = Task {
            try await payPalClient.handleReturn(successReturnURL, paymentType: .checkout)
        }

        await mockAPIClient.waitUntilPOSTSuspended()

        // Fail loudly rather than deadlocking on `tokenization.value` if the POST was never reached.
        guard mockAPIClient.isPOSTSuspended else {
            tokenization.cancel()
            return XCTFail("POST never suspended; the in-flight window could not be observed")
        }

        // The request is out but no response has arrived — the assertion must still be held.
        XCTAssertFalse(manager.didEndBackgroundTask)
        XCTAssertEqual(manager.endCallCount, 0)

        mockAPIClient.resumePOST()
        _ = try await tokenization.value

        XCTAssertTrue(manager.didEndBackgroundTask)
        XCTAssertEqual(manager.endCallCount, 1)
    }

    /// Regression test: when background time runs out the app suspends and the response never arrives, so
    /// the expiration handler must end the wait. Without cancelling the request, the caller's `await` never
    /// resumes and the merchant receives neither a nonce nor an error.
    @MainActor
    func testHandleReturn_whenBackgroundTaskExpires_failsWithExpirationError() async {
        let manager = makeMockBackgroundTaskManager()
        // The response never arrives, as when the app is suspended mid-request.
        mockAPIClient.shouldSuspendPOST = true

        let tokenization = Task {
            try await payPalClient.handleReturn(successReturnURL, paymentType: .checkout)
        }

        await mockAPIClient.waitUntilPOSTSuspended()

        guard mockAPIClient.isPOSTSuspended else {
            tokenization.cancel()
            return XCTFail("POST never suspended; expiration could not be simulated mid-request")
        }

        // Simulate iOS calling the expiration handler shortly before background time reaches 0.
        manager.expirationHandler?()

        do {
            _ = try await tokenization.value
            XCTFail("Expected error to be thrown")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, BTPayPalError.errorDomain)
            XCTAssertEqual(error.code, BTPayPalError.returnBackgroundTaskExpired.errorCode)
        }

        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTPayPalAnalytics.tokenizeFailed))

        XCTAssertEqual(manager.endCallCount, 1)
    }

    @MainActor
    func testHandleReturn_whenSystemDeniesBackgroundTask_doesNotEndBackgroundTask() async throws {
        // An empty `taskIDsToReturn` makes the mock return `.invalid`, as the system does when background
        // execution isn't possible.
        let manager = makeMockBackgroundTaskManager(grantingTaskID: false)
        mockAPIClient.cannedResponseBody = BTJSON(value: ["paypalAccounts": [["nonce": "a-nonce", "type": "PayPalAccount"]]])

        _ = try await payPalClient.handleReturn(successReturnURL, paymentType: .checkout)

        XCTAssertTrue(manager.didBeginBackgroundTask)
        XCTAssertFalse(manager.didEndBackgroundTask)
        XCTAssertEqual(manager.endCallCount, 0)
    }

    @MainActor
    func testHandleReturn_whenUserCancels_doesNotBeginBackgroundTask() async {
        let manager = makeMockBackgroundTaskManager()
        let cancelURL = URL(string: "bar://onetouch/v1/cancel?token=hermes_token")!

        do {
            _ = try await payPalClient.handleReturn(cancelURL, paymentType: .checkout)
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertFalse(manager.didBeginBackgroundTask)
        }
    }

    @MainActor
    func testHandleReturn_whenReturnURLActionIsInvalid_doesNotBeginBackgroundTask() async {
        let manager = makeMockBackgroundTaskManager()
        let invalidURL = URL(string: "bar://onetouch/v1/invalid")!

        do {
            _ = try await payPalClient.handleReturn(invalidURL, paymentType: .checkout)
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertFalse(manager.didBeginBackgroundTask)
        }
    }

    @MainActor
    func testHandleReturn_whenPayPalRequestIsMissing_doesNotBeginBackgroundTask() async {
        let manager = MockBackgroundTaskManager()
        manager.taskIDsToReturn = [grantedTaskID]
        payPalClient.backgroundTaskManager = manager
        payPalClient.payPalRequest = nil

        do {
            _ = try await payPalClient.handleReturn(successReturnURL, paymentType: .checkout)
            XCTFail("Expected error to be thrown")
        } catch let error as NSError {
            XCTAssertEqual(error.code, BTPayPalError.missingPayPalRequest.errorCode)
            XCTAssertFalse(manager.didBeginBackgroundTask)
        }
    }
}
