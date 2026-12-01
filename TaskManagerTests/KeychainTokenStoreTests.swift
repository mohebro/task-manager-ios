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
        try store.save("jwt-token")
        XCTAssertEqual(store.load(), "jwt-token")
        try store.save("jwt-token-2")
        XCTAssertEqual(store.load(), "jwt-token-2")
        store.delete()
        XCTAssertNil(store.load())
    }
}
