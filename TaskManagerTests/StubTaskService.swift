import Foundation
@testable import TaskManager

/// A TaskService stub for ViewModel tests: each operation runs a
/// handler the test sets, or throws if none is set. Calls are recorded
/// so tests can assert what the ViewModel asked for.
///
/// Cancellation is tested through this stub, not through URLSession:
/// on Linux, cancelling a Task does not stop a stubbed URLSession
/// request (the response is still delivered), so a URLProtocol-based
/// cancellation test cannot tell a working fix from a broken one.
/// The stub throws CancellationError directly; the APIClient test
/// covers the URLSession side (URLError.cancelled -> CancellationError).
@MainActor
final class StubTaskService: TaskService {
    struct ListArgs {
        let token: String
        let status: TaskStatus?
        let limit: Int
        let offset: Int
    }

    struct CreateArgs {
        let title: String
        let status: TaskStatus
        let assigneeID: UUID?
    }

    var listHandler: ((ListArgs) async throws -> [TaskItem])?
    var createHandler: ((String, String, TaskStatus, UUID?) async throws -> TaskItem)?
    private(set) var listCalls: [ListArgs] = []
    private(set) var createCalls: [CreateArgs] = []

    func listTasks(
        token: String, status: TaskStatus?, limit: Int, offset: Int
    ) async throws -> [TaskItem] {
        let args = ListArgs(token: token, status: status, limit: limit, offset: offset)
        listCalls.append(args)
        guard let handler = listHandler else { throw APIError.invalidResponse }
        return try await handler(args)
    }

    func createTask(
        token: String, title: String, status: TaskStatus, assigneeID: UUID?
    ) async throws -> TaskItem {
        createCalls.append(CreateArgs(title: title, status: status, assigneeID: assigneeID))
        guard let handler = createHandler else { throw APIError.invalidResponse }
        return try await handler(token, title, status, assigneeID)
    }
}

/// One task value for ViewModel tests, built directly (no JSON).
func makeTask(title: String = "Task", status: TaskStatus = .doing) -> TaskItem {
    TaskItem(
        id: UUID(), ownerID: UUID(), assigneeID: nil, title: title, description: "",
        status: status, createdAt: Date(), updatedAt: Date()
    )
}
