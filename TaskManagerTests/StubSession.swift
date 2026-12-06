import Foundation
@testable import TaskManager

/// A SessionProviding stub for ViewModel tests: a fixed token, a
/// TaskService stub, and a recorded signOut.
@MainActor
final class StubSession: SessionProviding {
    var token: String? = "jwt-token"
    var client: TaskService
    private(set) var signOutCalled = false

    init(client: TaskService) {
        self.client = client
    }

    func signOut() {
        signOutCalled = true
    }
}
