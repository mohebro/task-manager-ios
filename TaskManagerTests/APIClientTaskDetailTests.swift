@testable import TaskManager
import XCTest

/// Tests for the stage-2 task endpoints: GET /tasks/:id, PATCH
/// /tasks/:id and DELETE /tasks/:id. Kept in its own file so neither
/// test class grows past SwiftLint's type-body limit.
final class APIClientTaskDetailTests: XCTestCase {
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

    /// The body of a request decoded as a JSON dictionary, for
    /// asserting which keys a partial update actually sends.
    private func requestJSON(_ request: URLRequest) throws -> [String: Any] {
        let body = try requestBody(request)
        let object = try JSONSerialization.jsonObject(with: body)
        return try XCTUnwrap(object as? [String: Any])
    }

    private func taskJSON() -> String {
        """
        {
            "id": "22222222-2222-2222-2222-222222222222",
            "owner_id": "11111111-1111-1111-1111-111111111111",
            "assignee_id": null,
            "title": "Write the API",
            "description": "First draft",
            "status": "doing",
            "created_at": "2026-12-01T10:00:00Z",
            "updated_at": "2026-12-01T10:00:00Z"
        }
        """
    }

    private func taskID() throws -> UUID {
        try XCTUnwrap(UUID(uuidString: "22222222-2222-2222-2222-222222222222"))
    }

    func testGetTaskDecodesTask() async throws {
        var capturedRequest: URLRequest?
        StubURLProtocol.handler = { request in
            capturedRequest = request
            let response = try self.response(for: request, status: 200)
            return (response, Data(self.taskJSON().utf8))
        }
        let client = try makeClient()
        let id = try taskID()

        let task = try await client.getTask(token: "jwt-token", id: id)

        XCTAssertEqual(task.id, id)
        XCTAssertEqual(task.title, "Write the API")
        XCTAssertEqual(task.description, "First draft")
        XCTAssertEqual(task.status, .doing)
        let request = try XCTUnwrap(capturedRequest)
        XCTAssertEqual(request.url?.path, "/tasks/22222222-2222-2222-2222-222222222222")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer jwt-token")
    }

    func testGetTaskNotFound() async throws {
        StubURLProtocol.handler = { request in
            let response = try self.response(for: request, status: 404)
            return (response, Data("{\"error\":\"task not found\"}".utf8))
        }
        let client = try makeClient()

        do {
            _ = try await client.getTask(token: "jwt-token", id: taskID())
            XCTFail("Getting a missing task must fail")
        } catch let error as APIError {
            XCTAssertEqual(error, .notFound)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testUpdateTaskSendsOnlyChangedFields() async throws {
        var capturedRequest: URLRequest?
        StubURLProtocol.handler = { request in
            capturedRequest = request
            let response = try self.response(for: request, status: 200)
            return (response, Data(self.taskJSON().utf8))
        }
        let client = try makeClient()
        let id = try taskID()

        let updated = try await client.updateTask(
            token: "jwt-token", id: id, title: "Write the API", status: .review
        )

        XCTAssertEqual(updated.id, id)
        XCTAssertEqual(updated.title, "Write the API")
        let request = try XCTUnwrap(capturedRequest)
        XCTAssertEqual(request.url?.path, "/tasks/22222222-2222-2222-2222-222222222222")
        XCTAssertEqual(request.httpMethod, "PATCH")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try requestJSON(request)
        XCTAssertEqual(body["title"] as? String, "Write the API")
        XCTAssertEqual(body["status"] as? String, "review")
        XCTAssertNil(body["description"])
        XCTAssertNil(body["assignee_id"])
        XCTAssertNil(body["clear_assignee"])
    }

    func testUpdateTaskClearAssignee() async throws {
        var capturedRequest: URLRequest?
        StubURLProtocol.handler = { request in
            capturedRequest = request
            let response = try self.response(for: request, status: 200)
            return (response, Data(self.taskJSON().utf8))
        }
        let client = try makeClient()

        _ = try await client.updateTask(token: "jwt-token", id: taskID(), clearAssignee: true)

        let request = try XCTUnwrap(capturedRequest)
        XCTAssertEqual(request.httpMethod, "PATCH")
        let body = try requestJSON(request)
        XCTAssertEqual(body["clear_assignee"] as? Bool, true)
        XCTAssertNil(body["assignee_id"])
        XCTAssertNil(body["title"])
    }

    func testDeleteTaskSucceedsOn204() async throws {
        var capturedRequest: URLRequest?
        StubURLProtocol.handler = { request in
            capturedRequest = request
            let response = try self.response(for: request, status: 204)
            return (response, Data())
        }
        let client = try makeClient()
        let id = try taskID()

        try await client.deleteTask(token: "jwt-token", id: id)

        let request = try XCTUnwrap(capturedRequest)
        XCTAssertEqual(request.url?.path, "/tasks/22222222-2222-2222-2222-222222222222")
        XCTAssertEqual(request.httpMethod, "DELETE")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer jwt-token")
    }

    func testDeleteTaskNotFound() async throws {
        StubURLProtocol.handler = { request in
            let response = try self.response(for: request, status: 404)
            return (response, Data("{\"error\":\"task not found\"}".utf8))
        }
        let client = try makeClient()

        do {
            try await client.deleteTask(token: "jwt-token", id: taskID())
            XCTFail("Deleting a missing task must fail")
        } catch let error as APIError {
            XCTAssertEqual(error, .notFound)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
