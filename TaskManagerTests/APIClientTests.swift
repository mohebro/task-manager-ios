@testable import TaskManager
import XCTest

final class APIClientTests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        StubURLProtocol.handler = nil
    }

    override func tearDownWithError() throws {
        StubURLProtocol.handler = nil
        try super.tearDownWithError()
    }

    private func makeClient() throws -> APIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        let url = try XCTUnwrap(URL(string: "http://localhost:8080"))
        return APIClient(baseURL: url, session: URLSession(configuration: configuration))
    }

    private func response(for request: URLRequest, status: Int) throws -> HTTPURLResponse {
        let url = try XCTUnwrap(request.url)
        return try XCTUnwrap(
            HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)
        )
    }

    /// The body of a request as the stub sees it. On Apple platforms
    /// URLSession moves a request body into `httpBodyStream` before it
    /// reaches a URLProtocol, so `httpBody` is nil there; on Linux the
    /// body stays in `httpBody`. Read either one.
    private func requestBody(_ request: URLRequest) throws -> Data {
        if let body = request.httpBody {
            return body
        }
        let stream = try XCTUnwrap(request.httpBodyStream, "Request has no body to read.")
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }

    func testLoginDecodesUserAndToken() async throws {
        let json = """
        {
            "user": {
                "id": "11111111-1111-1111-1111-111111111111",
                "name": "Ali",
                "email": "ali@test.local",
                "created_at": "2026-12-01T10:00:00Z",
                "updated_at": "2026-12-01T10:00:00Z"
            },
            "token": "jwt-token"
        }
        """
        var capturedRequest: URLRequest?
        StubURLProtocol.handler = { request in
            capturedRequest = request
            let response = try self.response(for: request, status: 200)
            return (response, Data(json.utf8))
        }
        let client = try makeClient()

        let result = try await client.login(email: "ali@test.local", password: "test1234")

        XCTAssertEqual(result.token, "jwt-token")
        XCTAssertEqual(result.user.email, "ali@test.local")
        XCTAssertEqual(result.user.name, "Ali")
        let request = try XCTUnwrap(capturedRequest)
        XCTAssertEqual(request.url?.path, "/auth/login")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        let body = try requestBody(request)
        let decoded = try JSONDecoder().decode(LoginRequest.self, from: body)
        XCTAssertEqual(decoded.email, "ali@test.local")
        XCTAssertEqual(decoded.password, "test1234")
    }

    func testLoginWrongPasswordIsUnauthorized() async throws {
        StubURLProtocol.handler = { request in
            let response = try self.response(for: request, status: 401)
            let body = Data("{\"error\":\"invalid email or password\"}".utf8)
            return (response, body)
        }
        let client = try makeClient()

        do {
            _ = try await client.login(email: "ali@test.local", password: "wrong")
            XCTFail("Login with a wrong password must fail")
        } catch let error as APIError {
            XCTAssertEqual(error, .unauthorized)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testListTasksSendsFilterPaginationAndBearerToken() async throws {
        let json = """
        [{
            "id": "22222222-2222-2222-2222-222222222222",
            "owner_id": "11111111-1111-1111-1111-111111111111",
            "assignee_id": null,
            "title": "Write the API",
            "description": "",
            "status": "doing",
            "created_at": "2026-12-01T10:00:00.123456Z",
            "updated_at": "2026-12-01T10:00:00Z"
        }]
        """
        var capturedRequest: URLRequest?
        StubURLProtocol.handler = { request in
            capturedRequest = request
            let response = try self.response(for: request, status: 200)
            return (response, Data(json.utf8))
        }
        let client = try makeClient()

        let tasks = try await client.listTasks(
            token: "jwt-token", status: .doing, limit: 20, offset: 40
        )

        XCTAssertEqual(tasks.count, 1)
        let task = try XCTUnwrap(tasks.first)
        XCTAssertEqual(task.title, "Write the API")
        XCTAssertEqual(task.status, .doing)
        XCTAssertNil(task.assigneeID)
        let request = try XCTUnwrap(capturedRequest)
        XCTAssertEqual(request.url?.path, "/tasks")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer jwt-token")
        let url = try XCTUnwrap(request.url)
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let query = try XCTUnwrap(components.queryItems)
        XCTAssertTrue(query.contains(URLQueryItem(name: "status", value: "doing")))
        XCTAssertTrue(query.contains(URLQueryItem(name: "limit", value: "20")))
        XCTAssertTrue(query.contains(URLQueryItem(name: "offset", value: "40")))
    }

    func testCreateTaskSendsTitleStatusAndAssignee() async throws {
        let json = """
        {
            "id": "44444444-4444-4444-4444-444444444444",
            "owner_id": "11111111-1111-1111-1111-111111111111",
            "assignee_id": "33333333-3333-3333-3333-333333333333",
            "title": "New task",
            "description": "",
            "status": "todo",
            "created_at": "2026-12-01T10:00:00Z",
            "updated_at": "2026-12-01T10:00:00Z"
        }
        """
        var capturedRequest: URLRequest?
        StubURLProtocol.handler = { request in
            capturedRequest = request
            let response = try self.response(for: request, status: 201)
            return (response, Data(json.utf8))
        }
        let client = try makeClient()
        let assigneeID = try XCTUnwrap(UUID(uuidString: "33333333-3333-3333-3333-333333333333"))

        let created = try await client.createTask(
            token: "jwt-token", title: "New task", status: .todo, assigneeID: assigneeID
        )

        XCTAssertEqual(created.title, "New task")
        XCTAssertEqual(created.status, .todo)
        XCTAssertEqual(created.assigneeID, assigneeID)
        let request = try XCTUnwrap(capturedRequest)
        XCTAssertEqual(request.url?.path, "/tasks")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer jwt-token")
        let body = try requestBody(request)
        let decoded = try JSONDecoder().decode(CreateTaskRequest.self, from: body)
        XCTAssertEqual(decoded.title, "New task")
        XCTAssertEqual(decoded.status, .todo)
        XCTAssertEqual(decoded.assigneeID, assigneeID)
    }

    func testServerErrorMessageSurfaces() async throws {
        StubURLProtocol.handler = { request in
            let response = try self.response(for: request, status: 400)
            return (response, Data("{\"error\":\"title is required\"}".utf8))
        }
        let client = try makeClient()

        do {
            _ = try await client.createTask(
                token: "t", title: "", status: .backlog, assigneeID: nil
            )
            XCTFail("Creating a task with an empty title must fail")
        } catch let error as APIError {
            XCTAssertEqual(error, .server(status: 400, message: "title is required"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testCancelledRequestThrowsCancellationError() async throws {
        StubURLProtocol.handler = { _ in throw URLError(.cancelled) }
        let client = try makeClient()

        do {
            _ = try await client.listTasks(token: "t", status: nil, limit: 20, offset: 0)
            XCTFail("A cancelled request must fail")
        } catch is CancellationError {
            // Expected: a cancelled URLSession task surfaces as
            // CancellationError, so the ViewModels' catch handles it.
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
