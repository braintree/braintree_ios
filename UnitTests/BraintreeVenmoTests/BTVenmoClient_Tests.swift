import XCTest
import UIKit
@testable import BraintreeVenmo
@testable import BraintreeCore
@testable import BraintreeTestShared

class BTVenmoClient_Tests: XCTestCase {
    var mockAPIClient : MockAPIClient = MockAPIClient(authorization: "development_tokenization_key")
    var venmoRequest: BTVenmoRequest = BTVenmoRequest(paymentMethodUsage: .multiUse)
    var venmoClient: BTVenmoClient!

    override func setUp() {
        super.setUp()
        mockAPIClient = MockAPIClient(authorization: "development_tokenization_key")
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [
            "payWithVenmo" : [
                "environment": "sandbox",
                "merchantId": "venmo_merchant_id",
                "accessToken": "venmo-access-token"
            ]
        ])

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "createVenmoPaymentContext": [
                    "venmoPaymentContext": [
                        "id": "some-resource-id"
                    ]
                ]
            ]
        ])

        venmoClient = BTVenmoClient(
            authorization: "sandbox_9dbg82cq_dcpspy2brwdjr3qn",
            universalLink: URL(string: "https://mywebsite.com/braintree-payments")!
        )
        
        venmoClient.apiClient = mockAPIClient
    }

    func testTokenize_whenRemoteConfigurationFetchFails_callsBackWithConfigurationError() {
        mockAPIClient.cannedConfigurationResponseError = NSError(domain: "", code: 0, userInfo: nil)

        let expectation = expectation(description: "Tokenize fails with error")
        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertNil(venmoAccount)
            guard let error = error as NSError? else { XCTFail(); return }
            XCTAssertEqual(error.domain, BTVenmoError.errorDomain)
            expectation.fulfill()
        }

        waitForExpectations(timeout: 2)
    }

    func testTokenizeVenmoAccount_whenVenmoConfigurationDisabled_callsBackWithError() {
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [:] as [String: Any?])

        let expectation = expectation(description: "tokenization callback")
        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            guard let error = error as NSError? else { return }
            XCTAssertEqual(error.domain, BTVenmoError.errorDomain)
            XCTAssertEqual(error.code, BTVenmoError.disabled.errorCode)
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    func testTokenizeVenmoAccount_whenVenmoConfigurationMissing_callsBackWithError() {
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [:] as [String: Any?])

        let expectation = expectation(description: "tokenization callback")
        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            guard let error = error as NSError? else { return }
            XCTAssertEqual(error.domain, BTVenmoError.errorDomain)
            XCTAssertEqual(error.code, BTVenmoError.disabled.errorCode)
            expectation.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    func testTokenizeVenmoAccount_whenPaymentMethodUsageSet_createsPaymentContext() {
        let venmoRequest = BTVenmoRequest(paymentMethodUsage: .multiUse, displayName: "app-display-name")
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)

        XCTAssertEqual(mockAPIClient.lastPOSTAPIClientHTTPType, .graphQLAPI)
        let params = mockAPIClient.lastPOSTParameters as? NSDictionary
        if let inputDict = params?["variables"] as? NSDictionary,
           let input = inputDict["input"] as? [String: Any] {
            XCTAssertEqual("MOBILE_APP", input["customerClient"] as? String)
            XCTAssertEqual("venmo_merchant_id", input["merchantProfileId"] as? String)
            XCTAssertEqual("MULTI_USE", input["paymentMethodUsage"] as? String)
            XCTAssertEqual("CONTINUE", input["intent"] as? String)
            XCTAssertEqual("app-display-name", input["displayName"] as? String)
        }
    }

    func testTokenizeVenmoAccount_whenDisplayNameNotSet_createsPaymentContextWithoutDisplayName() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)

        XCTAssertEqual(mockAPIClient.lastPOSTAPIClientHTTPType, .graphQLAPI)
        let params = mockAPIClient.lastPOSTParameters as? NSDictionary
        if let inputDict = params?["variables"] as? NSDictionary,
           let input = inputDict["input"] as? [String: Any] {
            XCTAssertEqual("MOBILE_APP", input["customerClient"] as? String)
            XCTAssertEqual("venmo_merchant_id", input["merchantProfileId"] as? String)
            XCTAssertEqual("MULTI_USE", input["paymentMethodUsage"] as? String)
            XCTAssertEqual("CONTINUE", input["intent"] as? String)
        }
    }
    
    func testTokenizeVenmoAccount_whenEnrichedCustomerDataDisabled_doesNotAllowCollectingAddresses() {
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [
            "payWithVenmo" : [
                "environment": "sandbox",
                "merchantId": "venmo_merchant_id",
                "accessToken": "venmo-access-token",
                "enrichedCustomerDataEnabled": false
            ]
        ])
        
        let venmoRequest = BTVenmoRequest(
            paymentMethodUsage: .multiUse,
            collectCustomerBillingAddress: true,
            collectCustomerShippingAddress: true
        )
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()
        let expectation = expectation(description: "Tokenize fails with error")

        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            guard let error = error as NSError? else { return }
            XCTAssertEqual(error.code, BTVenmoError.enrichedCustomerDataDisabled.errorCode)
            expectation.fulfill()
        }

        waitForExpectations(timeout: 2)
    }

    func testTokenizeVenmoAccount_whenCollectAddressFlagsSet_createsPaymentContextWithTheRightFlags() {
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [
            "payWithVenmo" : [
                "environment": "sandbox",
                "merchantId": "venmo_merchant_id",
                "accessToken": "venmo-access-token",
                "enrichedCustomerDataEnabled": true
            ]
        ])
        
        let venmoRequest = BTVenmoRequest(
            paymentMethodUsage: .multiUse,
            collectCustomerBillingAddress: true,
            collectCustomerShippingAddress: true
        )

        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)
        
        XCTAssertEqual(mockAPIClient.lastPOSTAPIClientHTTPType, .graphQLAPI)
        let params = mockAPIClient.lastPOSTParameters as? NSDictionary
        if let inputDict = params?["variables"] as? NSDictionary,
           let input = inputDict["input"] as? [String: Any] {
            if let paysheetDetails = input["paysheetDetails"] as? String {
                if let jsonData = paysheetDetails.data(using: .utf8),
                   let json = try? JSONSerialization.jsonObject(with: jsonData, options: []) as? [String: Any] {
                    XCTAssertEqual("true", json["collectCustomerShippingAddress"] as? String)
                    XCTAssertEqual("true", json["collectCustomerBillingAddress"] as? String)
                }
            }
        }
    }
    
    func testTokenizeVenmoAccount_withAmountsAndLineItemsSet_createsPaymentContext() {
        let lineItem = BTVenmoLineItem(
            quantity: 1,
            unitAmount: "9",
            name: "name",
            kind: .debit,
            unitTaxAmount: "1",
            itemDescription: "some-description",
            productCode: "some-product-code",
            url: URL(string: "some.fake.url")!
        )
        
        let venmoRequest = BTVenmoRequest(
            paymentMethodUsage: .multiUse,
            subTotalAmount: "9",
            discountAmount: "9",
            taxAmount: "9",
            shippingAmount: "9",
            totalAmount: "9",
            lineItems: [lineItem]
        )
        
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)
        
        XCTAssertEqual(mockAPIClient.lastPOSTAPIClientHTTPType, .graphQLAPI)
        let params = mockAPIClient.lastPOSTParameters as? NSDictionary
        if let inputDict = params?["variables"] as? NSDictionary,
           let input = inputDict["input"] as? [String: Any] {
            XCTAssertEqual("MOBILE_APP", input["customerClient"] as? String)
            XCTAssertEqual("venmo_merchant_id", input["merchantProfileId"] as? String)
            
            if let paysheetDetails = input["paysheetDetails"] as? [String: Any] {
                XCTAssertEqual("false", paysheetDetails["collectCustomerShippingAddress"] as? String)
                XCTAssertEqual("false", paysheetDetails["collectCustomerBillingAddress"] as? String)
                
                if let transactionDetailsString = paysheetDetails["transactionDetails"] as? [String: Any] {
                    XCTAssertEqual(transactionDetailsString["totalAmount"] as? String, "9")
                    XCTAssertEqual(transactionDetailsString["subTotalAmount"] as? String, "9")
                    XCTAssertEqual(transactionDetailsString["discountAmount"] as? String, "9")
                    XCTAssertEqual(transactionDetailsString["taxAmount"] as? String, "9")
                    XCTAssertEqual(transactionDetailsString["shippingAmount"] as? String, "9")
                    if let lineItems = transactionDetailsString["lineItems"] as? [[String: Any]] {
                        XCTAssertEqual(lineItems.first?["quantity"] as? Int, 1)
                        XCTAssertEqual(lineItems.first?["name"] as? String, "name")
                        XCTAssertEqual(lineItems.first?["unitAmount"] as? String, "9")
                        XCTAssertEqual(lineItems.first?["type"] as? String, "DEBIT")
                        XCTAssertEqual(lineItems.first?["unitTaxAmount"] as? String, "1")
                        XCTAssertEqual(lineItems.first?["description"] as? String, "some-description")
                        XCTAssertEqual(lineItems.first?["productCode"] as? String, "some-product-code")
                        XCTAssertEqual(lineItems.first?["url"] as? String, "some.fake.url")
                    }
                }
            }
        }
    }
    
    func testTokenize_withoutLineItems_createsPaymentContextWithoutTransactionDetails() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)
        
        XCTAssertEqual(mockAPIClient.lastPOSTAPIClientHTTPType, .graphQLAPI)
        let params = mockAPIClient.lastPOSTParameters as! [String: Any]
        let queryParams = params["query"] as! String
        XCTAssertTrue(queryParams.contains("mutation CreateVenmoPaymentContext"))
        
        let inputParams = (params["variables"] as! [String: [String: Any]])["input"]
        let paysheetDetails = inputParams?["paysheetDetails"] as! [String: Any]
        XCTAssertNil(paysheetDetails["transactionDetails"])
    }

    func testTokenizeVenmoAccount_opensVenmoURLWithPaymentContextID() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)

        XCTAssertTrue(fakeApplication.openURLWasCalled)

        guard let urlComponents = fakeApplication.lastOpenURL.flatMap({ URLComponents(url: $0, resolvingAgainstBaseURL: false) }),
              let queryItems = urlComponents.queryItems else {
            XCTFail()
            return
        }

        XCTAssertEqual(urlComponents.scheme, "https")
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "braintree_merchant_id", value: "venmo_merchant_id")))
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "braintree_access_token", value: "venmo-access-token")))
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "braintree_environment", value: "sandbox")))
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "resource_id", value: "some-resource-id")))
    }

    func testTokenizeVenmoAccount_whenCannotParsePaymentContextID_callsBackWithError() {
        mockAPIClient.cannedResponseBody = BTJSON(value: ["random": ["lady_gaga": "poker_face"]])

        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Callback invoked")
        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertNil(venmoAccount)
            guard let error = error as NSError? else { return }
            XCTAssertEqual(error.domain, "com.braintreepayments.BTVenmoErrorDomain")
            XCTAssertEqual(error.code, BTVenmoError.invalidRedirectURL("").errorCode)
            XCTAssertEqual(error.localizedDescription, "Failed to parse a Venmo paymentContextID while constructing the requestURL. Please contact support.")
            expectation.fulfill()
        }

        waitForExpectations(timeout: 2)
    }

    func testTokenizeVenmoAccount_whenFetchPaymentContextIDFails_callsBackWithError() {
        mockAPIClient.cannedResponseError = NSError(domain: "Venmo Error", code: 100, userInfo: nil)

        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Callback invoked")
        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertNil(venmoAccount)
            guard let error = error as? NSError else { return }
            XCTAssertEqual(error.domain, "com.braintreepayments.BTVenmoErrorDomain")
            XCTAssertEqual(error.code, BTVenmoError.invalidRedirectURL("").errorCode)
            XCTAssertEqual(error.localizedDescription, "Failed to fetch a Venmo paymentContextID while constructing the requestURL.")
            expectation.fulfill()
        }

        waitForExpectations(timeout: 2)
    }

    func testTokenizeVenmoAccount_whenVenmoIsEnabledInControlPanelAndConfiguredCorrectly_opensVenmoURLWithParams() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)

        XCTAssertTrue(fakeApplication.openURLWasCalled)

        guard let urlComponents = fakeApplication.lastOpenURL.flatMap({ URLComponents(url: $0, resolvingAgainstBaseURL: false) }),
              let queryItems = urlComponents.queryItems else {
            XCTFail()
            return
        }

        XCTAssertEqual(urlComponents.scheme, "https")
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "braintree_merchant_id", value: "venmo_merchant_id")))
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "braintree_access_token", value: "venmo-access-token")))
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "braintree_environment", value: "sandbox")))
    }

    func testTokenizeVenmoAccount_whenReturnURLContainsPaymentContextID_getsResultFromPaymentContext() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback")
        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertNil(error)
            XCTAssertEqual(venmoAccount?.nonce, "fake-venmo-nonce")
            XCTAssertEqual(venmoAccount?.username, "fake-venmo-username")
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "node": [
                    "paymentMethodId": "fake-venmo-nonce",
                    "userName": "fake-venmo-username"
                ]
            ]
        ])
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?resource_id=12345")!)

        wait(for: [callbackExpectation], timeout: 2)
        
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTVenmoAnalytics.queryPaymentContextSucceeded))
    }

    func testTokenizeVenmoAccount_whenReturnURLContainsPaymentContextID_resetsConnectionsBeforeQuery() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback")
        venmoClient.tokenize(venmoRequest) { _, _ in
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": ["node": ["paymentMethodId": "fake-venmo-nonce", "userName": "fake-venmo-username"]]
        ])
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?resource_id=12345")!)

        wait(for: [callbackExpectation], timeout: 2)

        XCTAssertEqual(mockAPIClient.resetConnectionsCallCount, 1)
    }

    func testTokenizeVenmoAccount_whenReturnURLContainsNonce_andNoVaultRequest_makesNoNetworkCall_doesNotResetConnections() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback")
        venmoClient.tokenize(venmoRequest) { venmoAccount, _ in
            XCTAssertEqual(venmoAccount?.nonce, "fake-venmo-nonce")
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)

        BTVenmoClient.handleReturnURL(
            URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?paymentMethodNonce=fake-venmo-nonce&username=fake-venmo-username")!
        )

        wait(for: [callbackExpectation], timeout: 2)

        XCTAssertEqual(mockAPIClient.resetConnectionsCallCount, 0)
    }

    func testTokenizeVenmoAccount_whenReturnURLContainsPaymentContextID_andFetchPaymentContextFails_returnsError() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback")
        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertNotNil(error)
            XCTAssertNil(venmoAccount?.nonce)
            XCTAssertNil(venmoAccount?.username)
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)

        mockAPIClient.cannedResponseBody = nil
        mockAPIClient.cannedResponseError = NSError(domain: "some-domain", code: 1, userInfo: nil)
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?resource_id=12345")!)

        wait(for: [callbackExpectation], timeout: 2)
        
        XCTAssertTrue(self.mockAPIClient.postedAnalyticsEvents.contains(BTVenmoAnalytics.queryPaymentContextFailed))
    }

    func testTokenizeVenmoAccount_whenUsingTokenizationKeyAndAppSwitchSucceeds_tokenizesVenmoAccount() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback")
        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            guard let venmoAccount = venmoAccount else {
                XCTFail("Received an error: \(String(describing: error))")
                return
            }
            XCTAssertNil(error)
            XCTAssertEqual(venmoAccount.nonce, "fake-nonce")
            XCTAssertEqual(venmoAccount.username, "fake-username")
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?paymentMethodNonce=fake-nonce&username=fake-username")!)

        wait(for: [callbackExpectation], timeout: 2)
    }
    
    func testTokenizeVenmoAccount_whenUsingClientTokenAndAppSwitchSucceeds_tokenizesVenmoAccount() {
        mockAPIClient.authorization = try! BTClientToken(clientToken: TestClientTokenFactory.token(withVersion: 2))
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback")
        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            guard let venmoAccount = venmoAccount else {
                XCTFail("Received an error: \(String(describing: error))")
                return
            }
            XCTAssertNil(error)
            XCTAssertEqual(venmoAccount.nonce, "fake-nonce")
            XCTAssertEqual(venmoAccount.username, "fake-username")
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?paymentMethodNonce=fake-nonce&username=fake-username")!)

        wait(for: [callbackExpectation], timeout: 2)
    }

    func testTokenizeVenmoAccount_whenAppSwitchFails_callsBackWithError() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback invoked")
        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertNil(venmoAccount)
            guard let error = error as NSError? else { return }
            XCTAssertEqual(error.domain, "com.braintreepayments.BTVenmoAppSwitchReturnURLErrorDomain")
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/error")!)

        wait(for: [callbackExpectation], timeout: 2)
    }

    func testTokenizeVenmoAccount_vaultTrue_setsShouldVaultProperty() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback invoked")
        venmoRequest.vault = true

        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertTrue(self.venmoClient.shouldVault)
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?paymentMethodNonce=fake-nonce&username=fake-username")!)

        wait(for: [callbackExpectation], timeout: 2)
    }
    
    func testTokenizeVenmoAccount_vaultTrue_callsBackWithNonce() {
        mockAPIClient.authorization = try! BTClientToken(clientToken: TestClientTokenFactory.validClientToken)
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback invoked")
        venmoRequest.vault = true

        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertNil(error)
            XCTAssertEqual(venmoAccount?.username, "venmojoe")
            XCTAssertEqual(venmoAccount?.nonce, "abcd-venmo-nonce")
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "venmoAccounts": [[
                "type": "VenmoAccount",
                "nonce": "abcd-venmo-nonce",
                "description": "VenmoAccount",
                "consumed": false,
                "default": true,
                "details": [
                    "cardType": "Discover",
                    "username": "venmojoe"
                ]
            ] as [String: Any]]
        ])
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?paymentMethodNonce=fake-nonce&username=fake-username")!)

        wait(for: [callbackExpectation], timeout: 2)
    }
    
    func testTokenizeVenmoAccount_vaultTrue_sendsSucessAnalyticsEvent() {
        mockAPIClient.authorization = try! BTClientToken(clientToken: TestClientTokenFactory.validClientToken)
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback invoked")
        venmoRequest.vault = true

        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertNil(error)
            XCTAssertEqual(venmoAccount?.username, "venmojoe")
            XCTAssertEqual(venmoAccount?.nonce, "abcd-venmo-nonce")
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "venmoAccounts": [[
                "type": "VenmoAccount",
                "nonce": "abcd-venmo-nonce",
                "description": "VenmoAccount",
                "consumed": false,
                "default": true,
                "details": [
                    "cardType": "Discover",
                    "username": "venmojoe"
                ]
            ] as [String: Any]]
        ])
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?paymentMethodNonce=fake-nonce&username=fake-username")!)

        wait(for: [callbackExpectation], timeout: 2)

        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents.last!, BTVenmoAnalytics.tokenizeSucceeded)
        XCTAssertEqual(mockAPIClient.postedContextID, "some-resource-id")
    }

    func testTokenizeVenmoAccount_vaultTrue_sendsFailureAnalyticsEvent() {
        mockAPIClient.authorization = try! BTClientToken(clientToken: TestClientTokenFactory.validClientToken)
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback invoked")
        venmoRequest.vault = true

        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertNotNil(error)
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)

        mockAPIClient.cannedResponseError = NSError(domain: "Fake Error", code: 400, userInfo: nil)
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?paymentMethodNonce=fake-nonce&username=fake-username")!)

        wait(for: [callbackExpectation], timeout: 2)

        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents.last!, BTVenmoAnalytics.tokenizeFailed)
        XCTAssertEqual(mockAPIClient.postedContextID, "some-resource-id")
    }
    
    func testTokenize_sendsCreatePaymentContextStartedAnalyticsEvent() {
        mockAPIClient.authorization = try! BTClientToken(clientToken: TestClientTokenFactory.validClientToken)
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        venmoClient.tokenize(venmoRequest) { _, _ in }

        wait(for: [appSwitchExpectation], timeout: 1)

        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTVenmoAnalytics.createPaymentContextStarted))
    }

    func testTokenize_whenCreatePaymentContextSucceeds_sendsSucceededAnalyticsEvent() {
        mockAPIClient.authorization = try! BTClientToken(clientToken: TestClientTokenFactory.validClientToken)
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        venmoClient.tokenize(venmoRequest) { _, _ in }

        wait(for: [appSwitchExpectation], timeout: 1)

        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTVenmoAnalytics.createPaymentContextSucceeded))
    }

    func testTokenize_whenCreatePaymentContextFails_sendsFailedAnalyticsEvent() {
        mockAPIClient.authorization = try! BTClientToken(clientToken: TestClientTokenFactory.validClientToken)
        venmoClient.bundle = FakeBundle()

        mockAPIClient.cannedResponseError = NSError(domain: "Fake Error", code: 400, userInfo: nil)

        let callbackExpectation = expectation(description: "Callback invoked")

        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertNil(venmoAccount)
            XCTAssertNotNil(error)
            callbackExpectation.fulfill()
        }

        wait(for: [callbackExpectation], timeout: 2)

        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTVenmoAnalytics.createPaymentContextFailed))
    }
    
    func testTokenizeVenmoAccount_whenReturnURLContainsPaymentContextID_sendsQueryPaymentContextStartedAnalyticsEvent() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback")
        venmoClient.tokenize(venmoRequest) { _, _ in
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "node": [
                    "paymentMethodId": "fake-venmo-nonce",
                    "userName": "fake-venmo-username"
                ]
            ]
        ])
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?resource_id=12345")!)

        wait(for: [callbackExpectation], timeout: 2)

        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.contains(BTVenmoAnalytics.queryPaymentContextStarted))
    }

    func testTokenizeVenmoAccount_whenAppSwitchCanceled_callsBackWithCancelError() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        let callbackExpectation = expectation(description: "Callback invoked")
        venmoClient.tokenize(venmoRequest) { venmoAccount, error in
            XCTAssertNil(venmoAccount)
            XCTAssertNotNil(error)
            let error = error! as NSError
            XCTAssertEqual(error.localizedDescription, BTVenmoError.canceled.localizedDescription)
            XCTAssertEqual(error.code, 9)
            callbackExpectation.fulfill()
        }

        wait(for: [appSwitchExpectation], timeout: 1)
        BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/cancel")!)

        wait(for: [callbackExpectation], timeout: 2)
    }

    func testAuthorizeAccountWithProfileID_withNilProfileID_usesDefaultProfileIDAndAccessTokenFromConfiguration() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)

        XCTAssertTrue(fakeApplication.openURLWasCalled)
        guard let lastOpenURL = fakeApplication.lastOpenURL else {
            XCTFail("lastOpenURL should not be nil")
            return
        }
        XCTAssertEqual(lastOpenURL.scheme, "https")
        XCTAssertNotNil(lastOpenURL.absoluteString.range(of: "venmo_merchant_id"))
        XCTAssertNotNil(lastOpenURL.absoluteString.range(of: "venmo-access-token"))
    }

    func testAuthorizeAccountWithProfileID_withProfileID_usesProfileIDToAppSwitch() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        venmoRequest.profileID = "second_venmo_merchant_id"

        let expectation = expectation(description: "Tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)

        XCTAssertTrue(fakeApplication.openURLWasCalled)
        guard let lastOpenURL = fakeApplication.lastOpenURL else {
            XCTFail("lastOpenURL should not be nil")
            return
        }
        XCTAssertEqual(lastOpenURL.scheme, "https")
        XCTAssertNotNil(lastOpenURL.absoluteString.range(of: "second_venmo_merchant_id"))
        XCTAssertNotNil(lastOpenURL.absoluteString.range(of: "venmo-access-token"))
    }

    func testTokenizeVenmoAccount_whenIsFinalAmountSetAsTrue_createsPaymentContext() {
        venmoRequest.displayName = "app-display-name"
        venmoRequest.isFinalAmount = true

        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)

        XCTAssertEqual(mockAPIClient.lastPOSTAPIClientHTTPType, .graphQLAPI)
        let params = mockAPIClient.lastPOSTParameters as? NSDictionary
        if let inputDict = params?["variables"] as? NSDictionary,
           let input = inputDict["input"] as? [String: Any] {
            XCTAssertEqual("true", input["isFinalAmount"] as? String)
        }
    }

    func testTokenizeVenmoAccount_whenIsFinalAmountSetAsFalse_createsPaymentContext() {
        venmoRequest.displayName = "app-display-name"
        venmoRequest.isFinalAmount = false

        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let expectation = expectation(description: "Tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)

        XCTAssertEqual(mockAPIClient.lastPOSTAPIClientHTTPType, .graphQLAPI)
        let params = mockAPIClient.lastPOSTParameters as? NSDictionary
        if let inputDict = params?["variables"] as? NSDictionary,
           let input = inputDict["input"] as? [String: Any] {
            XCTAssertEqual("false", input["isFinalAmount"] as? String)
        }
    }
    
    func testTokenizeVenmoAccount_withRiskCorrelationID_setsItOnThePaymentContext() {
        venmoRequest.riskCorrelationID = "some_risk_correlation_id"
        
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()
        
        let expectation = expectation(description: "tokenize initiates app switch")
        venmoClient.tokenize(venmoRequest) { _, _ in }
        fakeApplication.onOpenURL = { expectation.fulfill() }
        waitForExpectations(timeout: 2)
        
        XCTAssertEqual(mockAPIClient.lastPOSTAPIClientHTTPType, .graphQLAPI)
        let params = mockAPIClient.lastPOSTParameters as? NSDictionary
        if let inputDict = params?["variables"] as? NSDictionary,
           let input = inputDict["input"] as? [String: Any] {
            XCTAssertEqual("some_risk_correlation_id", input["venmoRiskCorrelationId"] as? String)
        }
    }

    // MARK: - Analytics
    
    func testAPIClientMetadata_hasIntegrationSetToCustom() {
        let venmoClient = BTVenmoClient(
            authorization: "development_testing_integration_merchant_id",
            universalLink: URL(string: "https://mywebsite.com/braintree-payments")!
        )
        XCTAssertEqual(venmoClient.apiClient.metadata.integration, BTClientMetadataIntegration.custom)
    }

    func testTokenize_whenConfigurationIsInvalid_returnsError() async {
        venmoClient.application = FakeApplication()
        venmoClient.bundle = FakeBundle()
        mockAPIClient.cannedConfigurationResponseBody = nil

        do {
            let _ = try await venmoClient.tokenize(venmoRequest)
            XCTFail("Expected error to be thrown")
        } catch {
            let error = error as NSError
            XCTAssertNotNil(error)
            XCTAssertEqual(error.localizedDescription, BTVenmoError.fetchConfigurationFailed.localizedDescription)
        }
    }

    func testTokenize_whenVenmoRequest_setsVaultAnalyticsTag() async {
        let venmoRequest = BTVenmoRequest(paymentMethodUsage: .multiUse)
        let _ = try? await venmoClient.tokenize(venmoRequest)
        XCTAssertFalse(mockAPIClient.postedIsVaultRequest)
    }
    
    @MainActor
    func testHandleOpen_sendsHandleReturnStartedEvent() {
        let appSwitchURL = URL(string: "some-url")!
        venmoClient.handleOpen(appSwitchURL)
        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents.last!, BTVenmoAnalytics.handleReturnStarted)
    }
    
    func testInvokedOpenURLSuccessfully_whenSuccess_sendsAppSwitchSucceeded_withAppSwitchURL() {
        let eventName = BTVenmoAnalytics.appSwitchSucceeded
        let appSwitchURL = URL(string: "some-url")!
        venmoClient.invokedOpenURLSuccessfully(true, shouldVault: true, appSwitchURL: appSwitchURL) { _, _ in }
        
        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents.last!, eventName)
        XCTAssertEqual(mockAPIClient.postedAppSwitchURL[eventName], appSwitchURL.absoluteString)
    }
    
    func testInvokedOpenURLSuccessfully_whenFailure_sendsAppSwitchFailed_withAppSwitchURL() {
        let eventName = BTVenmoAnalytics.appSwitchFailed
        let appSwitchURL = URL(string: "some-url")!
        venmoClient.invokedOpenURLSuccessfully(false, shouldVault: true, appSwitchURL: appSwitchURL) { _, _ in }
        
        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents.first!, eventName)
        XCTAssertEqual(mockAPIClient.postedAppSwitchURL[eventName], appSwitchURL.absoluteString)
    }
    
    // MARK: - BTAppContextSwitchClient

    func testCanHandleReturnURL_withValidHost_andValidPath_returnsTrue() {
        XCTAssertTrue(BTVenmoClient.canHandleReturnURL(URL(string: "https://www.braintreesample.com/braintreeAppSwitchVenmo/success")!))
    }

    func testCanHandleReturnURL_withInvalidHost_andValidPath_returnsFalse() {
        let host = "bad-host"
        let path = "/vzero/auth/venmo/"
        XCTAssertFalse(BTVenmoClient.canHandleReturnURL(URL(string: "fake-scheme://\(host)\(path)fake-result")!))
    }

    func testCanHandleReturnURL_withValidHost_andInvalidPath_returnsFalse() {
        let host = "x-callback-url"
        let path = "/bad/path/"
        XCTAssertFalse(BTVenmoClient.canHandleReturnURL(URL(string: "fake-scheme://\(host)\(path)fake-result")!))
    }

    func testCanHandleReturnURL_withNoHost_andNoPath_returnsFalse() {
        XCTAssertFalse(BTVenmoClient.canHandleReturnURL(URL(string: "fake-scheme://")!))
    }

    // MARK: - openVenmoAppPageInAppStore

    func testGotoVenmoInAppStore_opensVenmoAppStoreURL() {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        venmoClient.openVenmoAppPageInAppStore()

        XCTAssertTrue(fakeApplication.openURLWasCalled)
        XCTAssertEqual(fakeApplication.lastOpenURL!.absoluteString, "https://itunes.apple.com/us/app/venmo-send-receive-money/id351727428")
    }
    
    // MARK: - Async/Await Tests
    
    func testTokenizeAsync_whenUsingTokenizationKeyAndAppSwitchSucceeds_returnsVenmoAccountNonce() async {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        Task {
            do {
                let venmoAccount = try await venmoClient.tokenize(venmoRequest)
                XCTAssertEqual(venmoAccount.nonce, "fake-nonce")
                XCTAssertEqual(venmoAccount.username, "fake-username")
            } catch {
                XCTFail("Should not throw error: \(error)")
            }
        }

        await fulfillment(of: [appSwitchExpectation], timeout: 1)
        await MainActor.run {
            BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/success?paymentMethodNonce=fake-nonce&username=fake-username")!)
        }
    }
    
    func testTokenizeAsync_whenAppSwitchFails_throwsError() async {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        Task {
            do {
                let _ = try await venmoClient.tokenize(venmoRequest)
                XCTFail("Should throw error")
            } catch let error as NSError {
                XCTAssertEqual(error.domain, "com.braintreepayments.BTVenmoAppSwitchReturnURLErrorDomain")
            }
        }

        await fulfillment(of: [appSwitchExpectation], timeout: 1)
        await MainActor.run {
            BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/error")!)
        }
    }
    
    func testTokenizeAsync_whenAppSwitchCanceled_throwsCanceledError() async {
        let fakeApplication = FakeApplication()
        venmoClient.application = fakeApplication
        venmoClient.bundle = FakeBundle()

        let appSwitchExpectation = expectation(description: "App switch initiated")
        fakeApplication.onOpenURL = { appSwitchExpectation.fulfill() }

        Task {
            do {
                let _ = try await venmoClient.tokenize(venmoRequest)
                XCTFail("Should throw error")
            } catch let error as NSError {
                XCTAssertEqual(error.localizedDescription, BTVenmoError.canceled.localizedDescription)
                XCTAssertEqual(error.code, 9)
            }
        }

        await fulfillment(of: [appSwitchExpectation], timeout: 1)
        await MainActor.run {
            BTVenmoClient.handleReturnURL(URL(string: "scheme://x-callback-url/vzero/auth/venmo/cancel")!)
        }
    }
    
    func testVaultAsync_whenSuccessful_returnsVaultedNonce() async throws {
        mockAPIClient.authorization = try! BTClientToken(clientToken: TestClientTokenFactory.validClientToken)
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "venmoAccounts": [[
                "type": "VenmoAccount",
                "nonce": "vaulted-venmo-nonce",
                "description": "VenmoAccount",
                "consumed": false,
                "default": true,
                "details": [
                    "cardType": "Discover",
                    "username": "venmojoe"
                ]
            ] as [String: Any]]
        ])
        
        let vaultedNonce = try await venmoClient.vault("fake-nonce")
        XCTAssertEqual(vaultedNonce.nonce, "vaulted-venmo-nonce")
        XCTAssertEqual(vaultedNonce.username, "venmojoe")
        XCTAssertTrue(vaultedNonce.isDefault)
    }

    func testVaultAsync_resetsConnectionsBeforePosting() async throws {
        mockAPIClient.authorization = try! BTClientToken(clientToken: TestClientTokenFactory.validClientToken)
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "venmoAccounts": [[
                "type": "VenmoAccount",
                "nonce": "vaulted-venmo-nonce",
                "description": "VenmoAccount",
                "consumed": false,
                "default": true,
                "details": ["username": "venmojoe"]
            ] as [String: Any]]
        ])

        _ = try await venmoClient.vault("fake-nonce")

        XCTAssertEqual(mockAPIClient.resetConnectionsCallCount, 1)
        XCTAssertEqual(mockAPIClient.lastPOSTPath, "v1/payment_methods/venmo_accounts")
    }
    
    func testVaultAsync_whenAPICallFails_throwsError() async {
        mockAPIClient.authorization = try! BTClientToken(clientToken: TestClientTokenFactory.validClientToken)
        mockAPIClient.cannedResponseError = NSError(domain: "Vault Error", code: 500, userInfo: nil)
        
        do {
            let _ = try await venmoClient.vault("fake-nonce")
            XCTFail("Should throw error")
        } catch let error as NSError {
            XCTAssertEqual(error.domain, "Vault Error")
            XCTAssertEqual(error.code, 500)
        }
    }
    
    func testVaultAsync_whenBodyIsNil_throwsInvalidBodyError() async {
        mockAPIClient.authorization = try! BTClientToken(clientToken: TestClientTokenFactory.validClientToken)
        mockAPIClient.cannedResponseBody = nil
        
        do {
            let _ = try await venmoClient.vault("fake-nonce")
            XCTFail("Should throw error")
        } catch let error as NSError {
            XCTAssertEqual(error.localizedDescription, BTVenmoError.invalidBodyReturned.localizedDescription)
        }
    }
}
