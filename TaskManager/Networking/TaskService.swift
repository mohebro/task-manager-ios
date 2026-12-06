import Foundation

/// The task operations the ViewModels need, as a protocol so tests can
/// substitute a stub. APIClient is the real implementation; the
/// ViewModels never need the concrete client type. Only the operations
/// the current ViewModels use are here — get/update/delete join when
/// the detail/edit ViewModels land.
protocol TaskService {
    func listTasks(
        token: String, status: TaskStatus?, limit: Int, offset: Int
    ) async throws -> [TaskItem]
    func createTask(
        token: String, title: String, status: TaskStatus, assigneeID: UUID?
    ) async throws -> TaskItem
}

extension APIClient: TaskService {}
