import Foundation

/// Talks to task-manager-backend. Every path, field and status code here
/// matches the backend's README / Swagger on master
/// (mohebro/task-manager-backend). No endpoint is guessed; see README.md
/// ("API contract") for the source of each one.
final class APIClient {
    /// One page of the task list. The backend default is 50; the app
    /// asks for 20 so a phone screen stays readable.
    static let pageSize = 20

    private let session: URLSession
    private let baseURL: URL

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    /// A fresh decoder per call: JSONDecoder is not guaranteed thread-safe,
    /// and requests run on URLSession's background threads.
    /// Go's time.Time encodes as RFC 3339, with fractional seconds only
    /// when they are non-zero, so both forms are tried.
    static func jsonDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            let fractional = ISO8601DateFormatter()
            fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = fractional.date(from: text) {
                return date
            }
            let standard = ISO8601DateFormatter()
            standard.formatOptions = [.withInternetDateTime]
            if let date = standard.date(from: text) {
                return date
            }
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Invalid date: \(text)"
            )
        }
        return decoder
    }

    // MARK: - Auth

    /// POST /auth/login -> 200 { user, token }; 401 on wrong credentials.
    func login(email: String, password: String) async throws -> AuthResponse {
        let request = try jsonRequest(
            path: "/auth/login", method: "POST",
            body: LoginRequest(email: email, password: password), token: nil
        )
        return try await perform(request, as: AuthResponse.self)
    }

    /// GET /auth/me -> 200 PublicUser. Used to validate a stored token.
    func me(token: String) async throws -> User {
        let request = try request(path: "/auth/me", method: "GET", token: token)
        return try await perform(request, as: User.self)
    }

    // MARK: - Tasks

    /// GET /tasks?status=&limit=&offset= -> 200 [TaskItem], oldest first.
    /// `status` nil lists all statuses. 400 on an invalid status or
    /// out-of-range pagination; 401 without a valid token.
    func listTasks(
        token: String, status: TaskStatus?, limit: Int = APIClient.pageSize, offset: Int = 0
    ) async throws -> [TaskItem] {
        var components = URLComponents(
            url: baseURL.appendingPathComponent("tasks"), resolvingAgainstBaseURL: false
        )
        var items: [URLQueryItem] = []
        if let status = status {
            items.append(URLQueryItem(name: "status", value: status.rawValue))
        }
        items.append(URLQueryItem(name: "limit", value: String(limit)))
        items.append(URLQueryItem(name: "offset", value: String(offset)))
        components?.queryItems = items
        guard let url = components?.url else {
            throw APIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return try await perform(request, as: [TaskItem].self)
    }

    /// POST /tasks -> 201 TaskItem. Status defaults to backlog on the
    /// server when empty; the app always sends one. An unknown assignee
    /// is a 400; an empty title is a 400.
    func createTask(
        token: String, title: String, status: TaskStatus, assigneeID: UUID?
    ) async throws -> TaskItem {
        let body = CreateTaskRequest(
            title: title, description: "", status: status, assigneeID: assigneeID
        )
        let request = try jsonRequest(path: "/tasks", method: "POST", body: body, token: token)
        return try await perform(request, as: TaskItem.self)
    }

    // MARK: - Private

    private func request(path: String, method: String, token: String?) throws -> URLRequest {
        guard let url = URL(string: path, relativeTo: baseURL) else {
            throw APIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let token = token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func jsonRequest<Body: Encodable>(
        path: String, method: String, body: Body, token: String?
    ) throws -> URLRequest {
        var request = try request(path: path, method: method, token: token)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        return request
    }

    private func perform<T: Decodable>(_ request: URLRequest, as _: T.Type) async throws -> T {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw APIError.network(error.localizedDescription)
        } catch {
            throw APIError.network(error.localizedDescription)
        }
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        guard (200 ... 299).contains(httpResponse.statusCode) else {
            throw errorForStatus(httpResponse.statusCode, data: data)
        }
        do {
            return try Self.jsonDecoder().decode(T.self, from: data)
        } catch {
            throw APIError.decoding
        }
    }

    private func errorForStatus(_ status: Int, data: Data) -> APIError {
        if status == 401 {
            return .unauthorized
        }
        if let errorResponse = try? Self.jsonDecoder().decode(ErrorResponse.self, from: data) {
            return .server(status: status, message: errorResponse.error)
        }
        return .server(status: status, message: "Request failed (\(status)).")
    }
}
