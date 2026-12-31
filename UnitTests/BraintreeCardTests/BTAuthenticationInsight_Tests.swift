import Testing
import BraintreeCore
@testable import BraintreeCard

@Suite("BTAuthenticationInsight")
struct BTAuthenticationInsight_Tests {

    @Test(
        "init(json:) sets a normalized regulationEnvironment",
        arguments: [
            (key: "regulationEnvironment", value: "unregulated", expected: "unregulated"),
            (key: "customerAuthenticationRegulationEnvironment", value: "unregulated", expected: "unregulated"),
            (key: "customerAuthenticationRegulationEnvironment", value: "UnReGuLaTeD", expected: "unregulated"),
            (key: "customerAuthenticationRegulationEnvironment", value: "PSDTWO", expected: "psd2")
        ]
    )
    func initWithJSON_whenRegulationEnvironmentIsPresent_setsNormalizedRegulationEnvironment(
        key: String,
        value: String,
        expected: String
    ) {
        let authInsight = BTAuthenticationInsight(json: BTJSON(value: [key: value]))

        #expect(authInsight.regulationEnvironment == expected)
    }

    @Test(
        "init(json:) sets regulationEnvironment to nil when the value is nil",
        arguments: ["regulationEnvironment", "customerAuthenticationRegulationEnvironment"]
    )
    func initWithJSON_whenRegulationEnvironmentIsNil_setsRegulationEnvironmentToNil(key: String) {
        let authInsight = BTAuthenticationInsight(json: BTJSON(value: [key: nil] as [String: Any?]))

        #expect(authInsight.regulationEnvironment == nil)
    }

    @Test("init(json:) sets regulationEnvironment to nil when no key is present")
    func initWithJSON_whenRegulationEnvironmentKeyIsNotPresent_setsRegulationEnvironmentToNil() {
        let authInsight = BTAuthenticationInsight(json: BTJSON(value: [:] as [String?: Any]))

        #expect(authInsight.regulationEnvironment == nil)
    }
}
