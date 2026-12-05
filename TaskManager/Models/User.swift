import Foundation

/// The public user shape the backend returns (model.PublicUser in
/// task-manager-backend/internal/model/user.go). No password hash is
/// ever returned, so there is nothing sensitive to strip here.
struct User: Decodable, Equatable {
    let id: UUID
    let name: String
    let email: String
    let createdAt: Date
    let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case email
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

/// Response of POST /auth/login (and /auth/register):
/// `{ "user": {...}, "token": "..." }`.
struct AuthResponse: Decodable {
    let user: User
    let token: String
}

/// Body of POST /auth/login.
struct LoginRequest: Codable {
    let email: String
    let password: String
}
