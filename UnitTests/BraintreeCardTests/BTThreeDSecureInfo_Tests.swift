import Testing
import BraintreeCore
@testable import BraintreeCard

@Suite("BTThreeDSecureInfo")
struct BTThreeDSecureInfo_Tests {

    @Test("init(json:) parses all fields")
    func initWithJSON_parsesAllFields() {
        let json = BTJSON(
            value: [
                "acsTransactionId": "fake-acs-transaction-id",
                "cavv": "fake-cavv",
                "dsTransactionId": "fake-txn-id",
                "eciFlag": "07",
                "enrolled": "Y",
                "liabilityShiftPossible": true,
                "liabilityShifted": false,
                "paresStatus": "U",
                "status": "lookup_enrolled",
                "threeDSecureAuthenticationId" : "3fg8syh4nsmq3nzrmv",
                "threeDSecureServerTransactionId": "fake-threedsecure-server-transaction-id",
                "threeDSecureVersion": "2.2.0",
                "xid": "fake-xid",
                "authentication": [
                    "transStatus": "Y",
                    "transStatusReason": "02"
                ],
                "lookup": [
                    "transStatus": "N",
                    "transStatusReason": "01"
                ]
            ] as [String: Any]
        )
        let info = BTThreeDSecureInfo(json: json)
        
        #expect(info.acsTransactionID == "fake-acs-transaction-id")
        #expect(info.cavv == "fake-cavv")
        #expect(info.dsTransactionID == "fake-txn-id")
        #expect(info.eciFlag == "07")
        #expect(info.enrolled == "Y")
        #expect(info.paresStatus == "U")
        #expect(info.status == "lookup_enrolled")
        #expect(info.threeDSecureAuthenticationID == "3fg8syh4nsmq3nzrmv")
        #expect(info.threeDSecureServerTransactionID == "fake-threedsecure-server-transaction-id")
        #expect(info.threeDSecureVersion == "2.2.0")
        #expect(info.xid == "fake-xid")
        #expect(info.liabilityShiftPossible)
        #expect(!info.liabilityShifted)
        #expect(info.wasVerified)
        #expect(info.authenticationTransactionStatus == "Y")
        #expect(info.authenticationTransactionStatusReason == "02")
        #expect(info.lookupTransactionStatus == "N")
        #expect(info.lookupTransactionStatusReason == "01")
    }
}
