import Testing
@testable import BraintreeAmericanExpress

@Suite("BTAmericanExpressAnalytics")
struct BTAmericanExpressAnalytics_Tests {

    @Test("getRewardsBalance analytics events use the expected names")
    func getRewardsBalanceAnalyticsEvents_haveExpectedEventNames() {
        #expect(BTAmericanExpressAnalytics.started == "amex:rewards-balance:started")
        #expect(BTAmericanExpressAnalytics.failed == "amex:rewards-balance:failed")
        #expect(BTAmericanExpressAnalytics.succeeded == "amex:rewards-balance:succeeded")
    }
}
