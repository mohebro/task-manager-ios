import Foundation
import Security

/// Storage for the JWT. Implementations must keep the token out of
/// UserDefaults: it is a credential, not a setting.
protocol TokenStore {
    func save(_ token: String) throws
    func load() -> String?
    func delete()
}

/// Keychain storage for the JWT (generic-password item).
/// `service` is injectable so unit tests can use their own item and
/// clean up after themselves instead of touching the app's token.
final class KeychainTokenStore: TokenStore {
    private let service: String
    private let account = "jwt"

    init(service: String = "com.mohebro.TaskManager.token") {
        self.service = service
    }

    func save(_ token: String) throws {
        guard let data = token.data(using: .utf8) else {
            throw KeychainError.encoding
        }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [kSecValueData as String: data]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecSuccess {
            return
        }
        if status == errSecItemNotFound {
            var newItem = query
            newItem[kSecValueData as String] = data
            let addStatus = SecItemAdd(newItem as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainError.unhandled(addStatus)
            }
            return
        }
        throw KeychainError.unhandled(status)
    }

    func load() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let token = String(data: data, encoding: .utf8)
        else {
            return nil
        }
        return token
    }

    func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

enum KeychainError: LocalizedError {
    case encoding
    case unhandled(OSStatus)

    var errorDescription: String? {
        switch self {
        case .encoding:
            return "The token could not be stored."
        case let .unhandled(status):
            return "Keychain error (\(status))."
        }
    }
}
