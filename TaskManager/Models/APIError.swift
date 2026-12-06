import Foundation

/// Error body the backend returns for every failure: `{ "error": "..." }`.
/// See handler.ErrorResponse in task-manager-backend.
struct ErrorResponse: Decodable {
    let error: String
}

enum APIError: LocalizedError, Equatable {
    case invalidURL
    case invalidResponse
    case unauthorized
    case notFound
    case server(status: Int, message: String)
    case decoding
    case network(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "The API address is not a valid URL."
        case .invalidResponse:
            return "The server returned an unexpected response."
        case .unauthorized:
            return "Your session expired. Please log in again."
        case .notFound:
            return "The task was not found."
        case let .server(_, message):
            return message
        case .decoding:
            return "The server response could not be understood."
        case let .network(message):
            return message
        }
    }
}
