import Testing
import Foundation
import BraintreeCore
@testable import BraintreeCard

@Suite("BTCardNonce")
struct BTCardNonce_Tests {

    // MARK: - Test Data

    /// Every card network, the raw brand string the API returns for it, and the resulting `type` description.
    private static let cardTypeCases: [(jsonValue: String, network: BTCardNetwork, type: String)] = [
        ("some unrecognized type", .unknown, "Unknown"),
        ("american express", .AMEX, "AMEX"),
        ("diners club", .dinersClub, "DinersClub"),
        ("discover", .discover, "Discover"),
        ("maestro", .maestro, "Maestro"),
        ("mastercard", .masterCard, "MasterCard"),
        ("jcb", .JCB, "JCB"),
        ("laser", .laser, "Laser"),
        ("solo", .solo, "Solo"),
        ("switch", .switch, "Switch"),
        ("unionpay", .unionPay, "UnionPay"),
        ("hiper", .hiper, "Hiper"),
        ("hipercard", .hipercard, "Hipercard"),
        ("uk maestro", .ukMaestro, "UKMaestro"),
        ("visa", .visa, "Visa")
    ]

    private static let binDataJSON: [String: Any] = [
        "prepaid": "Yes",
        "healthcare": "Yes",
        "debit": "No",
        "durbinRegulated": "No",
        "commercial": "Yes",
        "payroll": "No",
        "issuingBank": "US",
        "countryOfIssuance": "Something",
        "productId": "123"
    ]

    // MARK: - init(json:)

    @Test("init(json:) creates a nonce with the expected values")
    func initWithJSON_createsNonceWithExpectedValues() {
        let cardNonce = BTCardNonce(json: BTJSON(value: [
            "details": [
                "cardType": "Visa",
                "expirationMonth": "01",
                "expirationYear": "2020",
                "cardholderName": "Alyssa Edwards",
                "lastTwo": "11",
                "lastFour": "1111"
            ],
            "binData": Self.binDataJSON,
            "nonce": "fake-nonce",
            "threeDSecureInfo": [
                "liabilityShifted": true,
                "liabilityShiftPossible": true
            ],
            "authenticationInsight": [
                "regulationEnvironment": "UNREGULATED"
            ]
        ] as [String: Any]))

        #expect(cardNonce.threeDSecureInfo.liabilityShiftPossible)
        #expect(cardNonce.threeDSecureInfo.liabilityShifted)
        #expect(cardNonce.threeDSecureInfo.wasVerified)
        #expect(cardNonce.cardNetwork == .visa)
        #expect(cardNonce.expirationMonth == "01")
        #expect(cardNonce.expirationYear == "2020")
        #expect(cardNonce.cardholderName == "Alyssa Edwards")
        #expect(cardNonce.lastTwo == "11")
        #expect(cardNonce.lastFour == "1111")
        #expect(cardNonce.nonce == "fake-nonce")
        #expect(cardNonce.type == "Visa")
        #expect(cardNonce.binData.prepaid == "Yes")
        #expect(cardNonce.binData.healthcare == "Yes")
        #expect(cardNonce.binData.debit == "No")
        #expect(cardNonce.binData.durbinRegulated == "No")
        #expect(cardNonce.binData.commercial == "Yes")
        #expect(cardNonce.binData.payroll == "No")
        #expect(cardNonce.binData.issuingBank == "US")
        #expect(cardNonce.binData.countryOfIssuance == "Something")
        #expect(cardNonce.binData.productID == "123")
        #expect(cardNonce.authenticationInsight?.regulationEnvironment == "unregulated")
    }

    @Test("init(json:) sets authenticationInsight to nil when it is not present")
    func initWithJSON_whenAuthenticationInsightIsNotPresent_setsAuthenticationInsightToNil() {
        let cardNonce = BTCardNonce(json: BTJSON(value: ["nonce": "fake-nonce"]))

        #expect(cardNonce.authenticationInsight == nil)
    }

    @Test("init(json:) creates a nonce without 3D Secure info")
    func initWithJSON_withoutThreeDSecureInfo_createsNonceWithUnverifiedThreeDSecureInfo() {
        let cardNonce = BTCardNonce(json: BTJSON(value: [
            "details": [
                "cardType": "Visa",
                "lastTwo": "11",
                "lastFour": "1111"
            ],
            "binData": Self.binDataJSON,
            "nonce": "fake-nonce"
        ] as [String: Any]))

        #expect(!cardNonce.threeDSecureInfo.liabilityShiftPossible)
        #expect(!cardNonce.threeDSecureInfo.liabilityShifted)
        #expect(!cardNonce.threeDSecureInfo.wasVerified)
        #expect(cardNonce.cardNetwork == .visa)
        #expect(cardNonce.lastTwo == "11")
        #expect(cardNonce.lastFour == "1111")
        #expect(cardNonce.nonce == "fake-nonce")
        #expect(cardNonce.type == "Visa")
        #expect(cardNonce.binData.prepaid == "Yes")
        #expect(cardNonce.binData.healthcare == "Yes")
        #expect(cardNonce.binData.debit == "No")
        #expect(cardNonce.binData.durbinRegulated == "No")
        #expect(cardNonce.binData.commercial == "Yes")
        #expect(cardNonce.binData.payroll == "No")
        #expect(cardNonce.binData.issuingBank == "US")
        #expect(cardNonce.binData.countryOfIssuance == "Something")
        #expect(cardNonce.binData.productID == "123")
    }

    @Test("init(json:) ignores case when parsing the card type")
    func initWithJSON_ignoresCaseWhenParsingCardType() {
        let cardNonce = BTCardNonce(json: BTJSON(value: [
            "details": [
                "cardType": "vIsA",
                "lastTwo": "11",
                "lastFour": "1111"
            ],
            "nonce": "fake-nonce"
        ] as [String: Any]))

        #expect(cardNonce.cardNetwork == .visa)
        #expect(cardNonce.lastTwo == "11")
        #expect(cardNonce.lastFour == "1111")
        #expect(cardNonce.nonce == "fake-nonce")
        #expect(cardNonce.type == "Visa")
    }

    @Test("init(json:) parses every card type", arguments: cardTypeCases)
    func initWithJSON_parsesCardType(jsonValue: String, network: BTCardNetwork, type: String) {
        let cardNonce = BTCardNonce(json: BTJSON(value: [
            "details": [
                "cardType": jsonValue,
                "lastTwo": "11"
            ],
            "nonce": "fake-nonce"
        ] as [String: Any]))

        #expect(cardNonce.cardNetwork == network)
        #expect(cardNonce.type == type)
        #expect(!cardNonce.threeDSecureInfo.wasVerified)
    }

    @Test("init(json:) creates a default nonce from a payment method response")
    func initWithJSON_createsNonceWithExpectedValuesFromPaymentMethodResponse() {
        let cardNonce = BTCardNonce(json: BTJSON(value: [
            "consumed": false,
            "description": "ending in 31",
            "details": [
                "cardType": "American Express",
                "lastTwo": "31"
            ],
            "isLocked": false,
            "nonce": "0099b1d0-7a1c-44c3-b1e4-297082290bb9",
            "securityQuestions": ["cvv"],
            "threeDSecureInfo": NSNull(),
            "type": "CreditCard",
            "default": true
        ] as [String: Any]))

        #expect(cardNonce.nonce == "0099b1d0-7a1c-44c3-b1e4-297082290bb9")
        #expect(cardNonce.type == "AMEX")
        #expect(cardNonce.isDefault)
    }

    // MARK: - init(graphQLJSON:)

    @Test("init(graphQLJSON:) creates a nonce with the expected values")
    func initWithGraphQLJSON_createsNonceWithExpectedValues() {
        let cardNonce = BTCardNonce(graphQLJSON: BTJSON(value: [
            "token": "fake-nonce",
            "creditCard": [
                "brand": "Visa",
                "expirationMonth": "01",
                "expirationYear": "2020",
                "cardholderName": "Alyssa Edwards",
                "last4": "1111",
                "binData": [
                    "prepaid": "Yes",
                    "healthcare": "Yes",
                    "debit": "No",
                    "durbinRegulated": "No",
                    "commercial": "Yes",
                    "payroll": "No",
                    "issuingBank": "US",
                    "countryOfIssuance": "USA",
                    "productId": "123"
                ]
            ] as [String: Any],
            "authenticationInsight": [
                "customerAuthenticationRegulationEnvironment": "UNREGULATED"
            ]
        ] as [String: Any]))

        #expect(cardNonce.cardNetwork == .visa)
        #expect(cardNonce.expirationMonth == "01")
        #expect(cardNonce.expirationYear == "2020")
        #expect(cardNonce.cardholderName == "Alyssa Edwards")
        #expect(cardNonce.lastTwo == "11")
        #expect(cardNonce.lastFour == "1111")
        #expect(cardNonce.nonce == "fake-nonce")
        #expect(cardNonce.type == "Visa")
        #expect(cardNonce.binData.prepaid == "Yes")
        #expect(cardNonce.binData.healthcare == "Yes")
        #expect(cardNonce.binData.debit == "No")
        #expect(cardNonce.binData.durbinRegulated == "No")
        #expect(cardNonce.binData.commercial == "Yes")
        #expect(cardNonce.binData.payroll == "No")
        #expect(cardNonce.binData.issuingBank == "US")
        #expect(cardNonce.binData.countryOfIssuance == "USA")
        #expect(cardNonce.binData.productID == "123")
        #expect(cardNonce.authenticationInsight?.regulationEnvironment == "unregulated")
    }

    @Test("init(graphQLJSON:) sets authenticationInsight to nil when it is not present")
    func initWithGraphQLJSON_whenAuthenticationInsightIsNotPresent_setsAuthenticationInsightToNil() {
        let cardNonce = BTCardNonce(graphQLJSON: BTJSON(value: ["token": "fake-nonce"]))

        #expect(cardNonce.authenticationInsight == nil)
    }

    @Test("init(graphQLJSON:) ignores case when parsing the card brand")
    func initWithGraphQLJSON_ignoresCaseWhenParsingCardType() {
        let cardNonce = BTCardNonce(graphQLJSON: BTJSON(value: [
            "token": "fake-nonce",
            "creditCard": [
                "token": "fake-nonce",
                "brand": "vIsA",
                "last4": "1111"
            ]
        ] as [String: Any]))

        #expect(cardNonce.cardNetwork == .visa)
        #expect(cardNonce.lastTwo == "11")
        #expect(cardNonce.lastFour == "1111")
        #expect(cardNonce.nonce == "fake-nonce")
        #expect(cardNonce.type == "Visa")
    }

    @Test("init(graphQLJSON:) parses every card brand", arguments: cardTypeCases)
    func initWithGraphQLJSON_parsesCardType(jsonValue: String, network: BTCardNetwork, type: String) {
        let cardNonce = BTCardNonce(graphQLJSON: BTJSON(value: [
            "token": "fake-nonce",
            "creditCard": [
                "brand": jsonValue,
                "last4": "1111"
            ]
        ] as [String: Any]))

        #expect(cardNonce.cardNetwork == network)
        #expect(cardNonce.type == type)
    }

    @Test("init(graphQLJSON:) falls back to defaults for CVV-only tokenization")
    func initWithGraphQLJSON_withCVVOnlyTokenization_createsNonceWithDefaultValues() {
        let cardNonce = BTCardNonce(graphQLJSON: BTJSON(value: [
            "token": "fake-nonce",
            "creditCard": [
                "brand": nil,
                "last4": nil,
                "binData": nil
            ] as [String: Any?]
        ] as [String: Any]))

        #expect(cardNonce.cardNetwork == .unknown)
        #expect(cardNonce.lastTwo == "")
        #expect(cardNonce.lastFour == "")
        #expect(cardNonce.nonce == "fake-nonce")
        #expect(cardNonce.type == "Unknown")
        #expect(cardNonce.binData.prepaid == "Unknown")
        #expect(cardNonce.binData.healthcare == "Unknown")
        #expect(cardNonce.binData.debit == "Unknown")
        #expect(cardNonce.binData.durbinRegulated == "Unknown")
        #expect(cardNonce.binData.commercial == "Unknown")
        #expect(cardNonce.binData.payroll == "Unknown")
        #expect(cardNonce.binData.issuingBank == "")
        #expect(cardNonce.binData.countryOfIssuance == "")
        #expect(cardNonce.binData.productID == "")
    }
}
