import Testing
@testable import BraintreeTestShared
@testable import BraintreeCore
@testable import BraintreeSEPADirectDebit

@Suite("SEPADirectDebitAPI")
struct SEPADirectDebitAPI_Tests {

    let mockAPIClient = MockAPIClient(authorization: "development_client_key")
    let api: SEPADirectDebitAPI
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
        mandateType: .oneOff,
        merchantAccountID: "eur_pwpp_multi_account_merchant_account"
    )

    private static let successApprovalURL = """
    https://api.test19.stage.paypal.com/directdebit/mandate/authorize?cart_id=1JH42426EL748934W&auth_code=C21_A.AAdcUj4loKRxLtfw336KxbGY7dA7UsLJQTpZU3cE2h49eKkhN1OjFcLxxxzOGVzRiwOzGLlS_cS2BU4ZLKjMnR6lZSG2iQ
    """

    init() {
        api = SEPADirectDebitAPI(apiClient: mockAPIClient)
    }

    @Test("createMandate POSTs to the SEPA debit path")
    func createMandate_formatsPOSTURL() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: ["message": ["body": ["sepaDebitAccount": [:]]]])

        _ = try await api.createMandate(sepaDirectDebitRequest: sepaDirectDebitRequest)

        #expect(mockAPIClient.lastPOSTPath == "v1/sepa_debit")
    }

    @Test("createMandate formats the POST body")
    func createMandate_formatsPOSTBody() async throws {
        let sepaDirectDebitRequest = BTSEPADirectDebitRequest(
            accountHolderName: "fake-name",
            iban: "fake-iban",
            customerID: "fake-customer-id",
            billingAddress: BTPostalAddress(
                streetAddress: "fake-street-addres",
                extendedAddress: "fake-extended-address",
                locality: "fake-locality",
                countryCodeAlpha2: "fake-country-code",
                postalCode: "fake-postal-code",
                region: "fake-region"
            ),
            merchantAccountID: "fake-account-id",
            locale: "fr-FR"
        )
        mockAPIClient.cannedResponseBody = BTJSON(value: ["message": ["body": ["sepaDebitAccount": [:]]]])

        _ = try await api.createMandate(sepaDirectDebitRequest: sepaDirectDebitRequest)

        let lastPOSTParameters = try #require(mockAPIClient.lastPOSTParameters)
        #expect(lastPOSTParameters["merchant_account_id"] as? String == "fake-account-id")
        #expect(lastPOSTParameters["cancel_url"] as? String == "sdk.ios.braintree://sepa/cancel")
        #expect(lastPOSTParameters["return_url"] as? String == "sdk.ios.braintree://sepa/success")
        #expect(lastPOSTParameters["locale"] as? String == "fr-FR")

        let sepaDebit = try #require(lastPOSTParameters["sepa_debit"] as? [String: Any])
        #expect(sepaDebit["merchant_or_partner_customer_id"] as? String == "fake-customer-id")
        #expect(sepaDebit["mandate_type"] as? String == "ONE_OFF")
        #expect(sepaDebit["account_holder_name"] as? String == "fake-name")
        #expect(sepaDebit["iban"] as? String == "fake-iban")

        let billingAddress = try #require(sepaDebit["billing_address"] as? [String: String])
        #expect(billingAddress["address_line_1"] == "fake-street-addres")
        #expect(billingAddress["address_line_2"] == "fake-extended-address")
        #expect(billingAddress["admin_area_1"] == "fake-locality")
        #expect(billingAddress["admin_area_2"] == "fake-region")
        #expect(billingAddress["postal_code"] == "fake-postal-code")
        #expect(billingAddress["country_code"] == "fake-country-code")
    }

    @Test("createMandate returns a CreateMandateResult on success")
    func createMandate_onSuccessfulResponse_returnsCreateMandateResult() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(
            value: [
                "message": [
                    "body": [
                        "sepaDebitAccount": [
                            "approvalUrl": Self.successApprovalURL,
                            "last4": "2313",
                            "merchantOrPartnerCustomerId": "A0E243A0A200491D929D",
                            "bankReferenceToken": "QkEtWDZDQkpCUU5TWENDVw",
                            "mandateType": "ONE_OFF"
                        ]
                    ]
                ]
            ]
        )

        let result = try await api.createMandate(sepaDirectDebitRequest: sepaDirectDebitRequest)

        #expect(result.ibanLastFour == "2313")
        #expect(result.approvalURL == Self.successApprovalURL)
        #expect(result.bankReferenceToken == "QkEtWDZDQkpCUU5TWENDVw")
        #expect(result.customerID == "A0E243A0A200491D929D")
        #expect(result.mandateType == BTSEPADirectDebitMandateType.oneOff.description)
    }

    @Test("createMandate throws noBodyReturned when the response has no body")
    func createMandate_onNoBodyReturned_throwsError() async {
        mockAPIClient.cannedResponseBody = nil

        await #expect(throws: BTSEPADirectDebitError.noBodyReturned) {
            try await api.createMandate(sepaDirectDebitRequest: sepaDirectDebitRequest)
        }
    }

    @Test("tokenize returns a BTSEPADirectDebitNonce on success")
    func tokenize_onSuccessfulResponse_returnsSEPADirectDebitNonce() async throws {
        let createMandateResult = CreateMandateResult(
            json: BTJSON(
                value: [
                    "message": [
                        "body": [
                            "sepaDebitAccount": [
                                "approvalUrl": Self.successApprovalURL,
                                "last4": "1234",
                                "merchantOrPartnerCustomerId": "a-customer-id",
                                "bankReferenceToken": "a-bank-reference-token",
                                "mandateType": "ONE_OFF"
                            ]
                        ]
                    ]
                ]
            )
        )
        mockAPIClient.cannedResponseBody = BTJSON(
            value: [
                "nonce": "a-fake-payment-method-nonce",
                "details": [
                    "ibanLastChars": "1234",
                    "merchantOrPartnerCustomerId": "a-customer-id",
                    "mandateType": "RECURRENT"
                ]
            ] as [String: Any]
        )

        let nonce = try await api.tokenize(createMandateResult: createMandateResult)

        #expect(nonce.nonce == "a-fake-payment-method-nonce")
        #expect(nonce.ibanLastFour == "1234")
        #expect(nonce.customerID == "a-customer-id")
        #expect(nonce.mandateType == .recurrent)
    }
}
