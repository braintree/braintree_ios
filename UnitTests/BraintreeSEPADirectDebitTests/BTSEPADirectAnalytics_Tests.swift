import Testing
@testable import BraintreeSEPADirectDebit

@Suite("BTSEPADirectAnalytics")
struct BTSEPADirectAnalytics_Tests {

    @Test(
        "analytics events have the expected names",
        arguments: [
            (BTSEPADirectAnalytics.tokenizeStarted, "sepa:tokenize:started"),
            (BTSEPADirectAnalytics.tokenizeSucceeded, "sepa:tokenize:succeeded"),
            (BTSEPADirectAnalytics.tokenizeFailed, "sepa:tokenize:failed"),
            (BTSEPADirectAnalytics.challengeCanceled, "sepa:tokenize:challenge:canceled"),
            (BTSEPADirectAnalytics.createMandateChallengeRequired, "sepa:tokenize:create-mandate:challenge-required"),
            (BTSEPADirectAnalytics.createMandateSucceeded, "sepa:tokenize:create-mandate:succeeded"),
            (BTSEPADirectAnalytics.createMandateFailed, "sepa:tokenize:create-mandate:failed"),
            (BTSEPADirectAnalytics.challengePresentationSucceeded, "sepa:tokenize:challenge-presentation:succeeded"),
            (BTSEPADirectAnalytics.challengePresentationFailed, "sepa:tokenize:challenge-presentation:failed"),
            (BTSEPADirectAnalytics.challengeFailed, "sepa:tokenize:challenge:failed"),
            (BTSEPADirectAnalytics.challengeSucceeded, "sepa:tokenize:challenge:succeeded")
        ]
    )
    func analyticsEvents_haveExpectedNames(event: String, expectedName: String) {
        #expect(event == expectedName)
    }
}
