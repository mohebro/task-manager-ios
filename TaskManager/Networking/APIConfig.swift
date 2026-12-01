import Foundation

/// The API base address, configurable because the backend runs on Neo's
/// Suz / local machine, not at a fixed host. Stored in UserDefaults:
/// it is an address, not a secret. The JWT itself lives in the Keychain.
/// Default is the backend's local address (docker-compose: port 8080).
enum APIConfig {
    static let defaultBaseURLString = "http://localhost:8080"
    static let storageKey = "apiBaseURL"

    static var storedBaseURLString: String {
        get {
            UserDefaults.standard.string(forKey: storageKey) ?? defaultBaseURLString
        }
        set {
            UserDefaults.standard.set(normalized(newValue), forKey: storageKey)
        }
    }

    /// The base URL to build requests from. Falls back to the default
    /// when the stored string is somehow unusable.
    static var baseURL: URL {
        if let url = URL(string: storedBaseURLString) {
            return url
        }
        return URL(string: defaultBaseURLString) ?? URL(fileURLWithPath: "/")
    }

    /// Trims whitespace and trailing slashes; returns the default when empty.
    static func normalized(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while value.hasSuffix("/") {
            value.removeLast()
        }
        return value.isEmpty ? defaultBaseURLString : value
    }

    /// True only for an http(s) URL with a host. Used by the settings UI
    /// before saving; the app never sends a request to an invalid address.
    static func isValidBaseURL(_ raw: String) -> Bool {
        guard let url = URL(string: normalized(raw)),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              url.host != nil
        else {
            return false
        }
        return true
    }
}
