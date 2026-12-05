import Combine
import Foundation

/// Session state for the whole app: the token, the signed-in user, and
/// an APIClient rebuilt whenever the base URL changes.
@MainActor
final class AppState: ObservableObject {
    @Published private(set) var user: User?
    @Published private(set) var isRestoringSession = false
    @Published private(set) var restoreError: String?

    private(set) var client: APIClient

    private let tokenStore: TokenStore

    var isSignedIn: Bool {
        user != nil
    }

    var token: String? {
        tokenStore.load()
    }

    init(tokenStore: TokenStore = KeychainTokenStore()) {
        self.tokenStore = tokenStore
        client = APIClient(baseURL: APIConfig.baseURL)
    }

    /// Rebuild the client after the base URL changed (API address screen).
    func refreshClient() {
        client = APIClient(baseURL: APIConfig.baseURL)
    }

    /// On launch: if a token is stored, check it with GET /auth/me.
    /// A 401 drops the token and shows login. Any other failure keeps
    /// the token and reports the error on the login screen, so a
    /// backend that is simply down does not log the user out.
    func restoreSession() async {
        guard let token = token else {
            return
        }
        isRestoringSession = true
        defer { isRestoringSession = false }
        do {
            restoreError = nil
            user = try await client.me(token: token)
        } catch let error as APIError {
            if error == .unauthorized {
                tokenStore.delete()
                user = nil
            } else {
                restoreError = error.localizedDescription
            }
        } catch {
            restoreError = error.localizedDescription
        }
    }

    /// POST /auth/login. On success the token goes to the Keychain and
    /// the user is kept in memory; the token is never in UserDefaults.
    func signIn(email: String, password: String) async throws {
        let response = try await client.login(email: email, password: password)
        try tokenStore.save(response.token)
        user = response.user
    }

    func signOut() {
        tokenStore.delete()
        user = nil
    }
}
