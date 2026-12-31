import Testing
import Foundation
@testable import BraintreeSEPADirectDebit
@testable import BraintreeCore

@Suite("CreateMandateResult")
struct CreateMandateResult_Tests {

    @Test("init(json:) parses the create mandate response")
    func initWithJSON_parsesResponse() throws {
        let jsonString = """
        {
            "message": {
                "body": {
                    "sepaDebitAccount": {
                        "paypalV2OrderId": "3M4823521V931154L",
                        "approvalUrl": "https://api.test19.stage.paypal.com/directdebit/mandate/authorize?cart_id=3M4823521V931154L\\u0026auth_code=C21_A.AAfdeSkAgu3HOvz2APRL9II1frofQCtCCwnCWJuSTDxy46cC1X7C3DQwJjanPG9j578EIYVHpl12GLAptqwl7AMAQB6eQA",
                        "last4":"4020",
                        "merchantOrPartnerCustomerId":"FE08BE5DFE6445A08429",
                        "bankReferenceToken":"QkEtNE41NkpHTjgyQTlZQQ",
                        "mandateType":"ONE_OFF"
                    }
                },
                "success?":true
            }
        }
        """
        let data = try #require(jsonString.data(using: .utf8))

        let result = CreateMandateResult(json: BTJSON(data: data))

        #expect(result.bankReferenceToken == "QkEtNE41NkpHTjgyQTlZQQ")
        #expect(result.ibanLastFour == "4020")
        #expect(result.customerID == "FE08BE5DFE6445A08429")
        #expect(result.mandateType == "ONE_OFF")
        #expect(
            result.approvalURL
            == "https://api.test19.stage.paypal.com/directdebit/mandate/authorize?cart_id=3M4823521V931154L&auth_code=C21_A.AAfdeSkAgu3HOvz2APRL9II1frofQCtCCwnCWJuSTDxy46cC1X7C3DQwJjanPG9j578EIYVHpl12GLAptqwl7AMAQB6eQA"
        )
    }

    @Test("init(json:) treats a missing approval URL as an already approved mandate")
    func initWithJSON_missingApprovalURL_defaultsToAlreadyApproved() {
        let result = CreateMandateResult(json: BTJSON(value: ["message": ["body": ["sepaDebitAccount": [:]]]]))

        #expect(result.approvalURL == CreateMandateResult.mandateAlreadyApprovedURLString)
    }
}
