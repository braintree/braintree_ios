import Testing
import Foundation
@testable import BraintreeCore

@Suite("BTHTTP resetConnections")
struct BTHTTP_ResetConnections_Tests {

    @Test("resetConnections completes and leaves the session usable")
    func resetConnections_keepsSessionUsable() async throws {
        let http = BTHTTP(authorization: try TokenizationKey("development_tokenization_key"))
        let session = http.session

        await http.resetConnections()

        #expect(http.session === session)
    }
}
