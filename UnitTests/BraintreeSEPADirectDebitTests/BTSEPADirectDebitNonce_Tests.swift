import Testing
import BraintreeCore
@testable import BraintreeSEPADirectDebit

@Suite("BTSEPADirectDebitNonce")
struct BTSEPADirectDebitNonce_Tests {

    @Test("init(json:) creates a nonce with the expected values")
    func initWithJSON_createsNonceWithExpectedValues() throws {
        let sepaDebitNonce = try #require(
            BTSEPADirectDebitNonce(
                json: BTJSON(
                    value: [
                        "type": "SEPADebit",
                        "nonce": "1194c322-9763-08b7-4777-0b9b5e5cc3e4",
                        "description": "SEPA Debit",
                        "consumed": false,
                        "details": [
                            "ibanLastChars": "1234",
                            "merchantOrPartnerCustomerId": "a-customer-id",
                            "mandateType": "ONE_OFF"
                        ]
                    ] as [String: Any]
                )
            )
        )

        #expect(sepaDebitNonce.nonce == "1194c322-9763-08b7-4777-0b9b5e5cc3e4")
        #expect(sepaDebitNonce.ibanLastFour == "1234")
        #expect(sepaDebitNonce.customerID == "a-customer-id")
        #expect(sepaDebitNonce.mandateType == .oneOff)
    }
}
