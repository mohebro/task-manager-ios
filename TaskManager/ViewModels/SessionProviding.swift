import Foundation

/// What a task ViewModel needs from the app session: the stored token,
/// an APIClient for the current base URL, and a way to sign out.
/// @MainActor so the ViewModels (also @MainActor) can use it without
/// hopping. AppState conforms; tests use a stub.
@MainActor
protocol SessionProviding: AnyObject {
    var token: String? { get }
    var client: TaskService { get }
    func signOut()
}

extension AppState: SessionProviding {}
