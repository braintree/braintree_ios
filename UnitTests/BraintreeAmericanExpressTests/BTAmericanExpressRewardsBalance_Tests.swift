import Testing
import BraintreeCore
@testable import BraintreeAmericanExpress

@Suite("BTAmericanExpressRewardsBalance")
struct BTAmericanExpressRewardsBalance_Tests {

    @Test("init(json:) parses a success response")
    func initWithJSON_parsesSuccessJSON() throws {
        let jsonString =
            """
            {
                "conversionRate": "0.0070",
                "currencyAmount": "316795.03",
                "currencyIsoCode": "USD",
                "requestId": "715f4712-8690-49ed-8cc5-d7fb1c2d",
                "rewardsUnit": "Points",
                "rewardsAmount": "45256433"
            }
            """

        let data = try #require(jsonString.data(using: .utf8))
        let rewardsBalance = BTAmericanExpressRewardsBalance(json: BTJSON(data: data))

        #expect(rewardsBalance.conversionRate == "0.0070")
        #expect(rewardsBalance.currencyAmount == "316795.03")
        #expect(rewardsBalance.currencyIsoCode == "USD")
        #expect(rewardsBalance.requestID == "715f4712-8690-49ed-8cc5-d7fb1c2d")
        #expect(rewardsBalance.rewardsAmount == "45256433")
        #expect(rewardsBalance.rewardsUnit == "Points")
        #expect(rewardsBalance.errorCode == nil)
        #expect(rewardsBalance.errorMessage == nil)
    }

    @Test("init(json:) parses an error response")
    func initWithJSON_parsesErrorJSON() throws {
        let jsonString =
            """
            {
              "error": {
                "code": "abv6178",
                "message": "Rewards balance error message"
              }
            }
            """

        let data = try #require(jsonString.data(using: .utf8))
        let rewardsBalance = BTAmericanExpressRewardsBalance(json: BTJSON(data: data))

        #expect(rewardsBalance.errorCode == "abv6178")
        #expect(rewardsBalance.errorMessage == "Rewards balance error message")
        #expect(rewardsBalance.conversionRate == nil)
        #expect(rewardsBalance.currencyAmount == nil)
        #expect(rewardsBalance.currencyIsoCode == nil)
        #expect(rewardsBalance.requestID == nil)
        #expect(rewardsBalance.rewardsAmount == nil)
        #expect(rewardsBalance.rewardsUnit == nil)
    }
}
