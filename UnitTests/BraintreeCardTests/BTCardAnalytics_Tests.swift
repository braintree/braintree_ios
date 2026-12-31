import Testing
@testable import BraintreeCard

@Suite("BTCardAnalytics")
struct BTCardAnalytics_Tests {

    @Test("tokenize analytics events use the expected names")
    func tokenizeAnalyticEvents_haveExpectedEventNames() {
        #expect(BTCardAnalytics.cardTokenizeStarted == "card:tokenize:started")
        #expect(BTCardAnalytics.cardTokenizeFailed == "card:tokenize:failed")
        #expect(BTCardAnalytics.cardTokenizeSucceeded == "card:tokenize:succeeded")
    }
}
