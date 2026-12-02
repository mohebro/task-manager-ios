@testable import TaskManager
import XCTest

final class KeychainTokenStoreTests: XCTestCase {
    /// A service of its own, so these tests never touch the app's token.
    private let service = "com.mohebro.TaskManager.tests"

    func testSaveLoadDeleteRoundTrip() throws {
        let store = KeychainTokenStore(service: service)
        store.delete()
        defer { store.delete() }

        XCTAssertNil(store.load())
        // On CI the app is built with CODE_SIGNING_ALLOWED=NO, so it has
        // no application-identifier entitlement and the simulator's
        // keychain answers errSecMissingEntitlement (-34018). That is an
        // environment limit, not an app bug: skip instead of failing,
        // and run this test on a signed app or a real device.
        do {
            try store.save("jwt-token")
        } catch let error as KeychainError {
            if case let .unhandled(status) = error {
                try XCTSkipIf(
                    status == -34018,
                    "Keychain unavailable in this environment (errSecMissingEntitlement)."
                )
            }
            throw error
        }
        XCTAssertEqual(store.load(), "jwt-token")
        try store.save("jwt-token-2")
        XCTAssertEqual(store.load(), "jwt-token-2")
        store.delete()
        XCTAssertNil(store.load())
    }
}
