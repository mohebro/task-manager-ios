import Foundation

/// One task, exactly as the backend returns it (GET /tasks, POST /tasks).
/// Field names match the Go model in task-manager-backend/internal/model/task.go.
///
/// Named TaskItem, not Task: Swift's concurrency `Task` type would collide
/// with a model called Task in every view that starts async work.
struct TaskItem: Identifiable, Decodable, Equatable {
    let id: UUID
    let ownerID: UUID
    let assigneeID: UUID?
    let title: String
    let description: String
    let status: TaskStatus
    let createdAt: Date
    let updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case ownerID = "owner_id"
        case assigneeID = "assignee_id"
        case title
        case description
        case status
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}

enum TaskStatus: String, CaseIterable, Codable {
    case backlog
    case todo
    case doing
    case review
    case done

    var displayName: String {
        switch self {
        case .backlog: return "Backlog"
        case .todo: return "To Do"
        case .doing: return "Doing"
        case .review: return "Review"
        case .done: return "Done"
        }
    }
}

/// Body of POST /tasks. `description` is sent as "" in stage 1: the create
/// form has title + status + optional assignee only. A nil assignee encodes
/// as JSON null, which the backend reads the same as leaving it out
/// (see the comment on UpdateTaskInput in the backend's task.go).
struct CreateTaskRequest: Codable {
    let title: String
    let description: String
    let status: TaskStatus
    let assigneeID: UUID?

    enum CodingKeys: String, CodingKey {
        case title
        case description
        case status
        case assigneeID = "assignee_id"
    }
}
