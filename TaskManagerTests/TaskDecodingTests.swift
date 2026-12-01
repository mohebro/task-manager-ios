@testable import TaskManager
import XCTest

final class TaskDecodingTests: XCTestCase {
    private func taskJSON(status: String, assignee: String, createdAt: String) -> String {
        """
        {
            "id": "22222222-2222-2222-2222-222222222222",
            "owner_id": "11111111-1111-1111-1111-111111111111",
            "assignee_id": \(assignee),
            "title": "Write the API",
            "description": "Docs too",
            "status": "\(status)",
            "created_at": "\(createdAt)",
            "updated_at": "2026-12-01T10:00:00Z"
        }
        """
    }

    func testTaskDecodesAllStatuses() throws {
        let decoder = APIClient.jsonDecoder()
        for status in TaskStatus.allCases {
            let json = taskJSON(
                status: status.rawValue, assignee: "null",
                createdAt: "2026-12-01T10:00:00Z"
            )
            let task = try decoder.decode(TaskItem.self, from: Data(json.utf8))
            XCTAssertEqual(task.status, status)
            XCTAssertEqual(task.title, "Write the API")
            XCTAssertEqual(task.description, "Docs too")
            XCTAssertNil(task.assigneeID)
        }
    }

    func testTaskDecodesFractionalSecondDatesAndAssignee() throws {
        let decoder = APIClient.jsonDecoder()
        let json = taskJSON(
            status: "doing",
            assignee: "\"33333333-3333-3333-3333-333333333333\"",
            createdAt: "2026-12-01T10:00:00.123456Z"
        )
        let task = try decoder.decode(TaskItem.self, from: Data(json.utf8))
        XCTAssertEqual(task.status, .doing)
        XCTAssertEqual(task.assigneeID?.uuidString, "33333333-3333-3333-3333-333333333333")
        let expected = ISO8601DateFormatter().date(from: "2026-12-01T10:00:00Z")
        XCTAssertEqual(task.updatedAt, expected)
        XCTAssertTrue(task.createdAt > task.updatedAt)
    }

    func testTaskDecodingFailsOnUnknownStatus() {
        let decoder = APIClient.jsonDecoder()
        let json = taskJSON(
            status: "blocked", assignee: "null", createdAt: "2026-12-01T10:00:00Z"
        )
        XCTAssertThrowsError(
            try decoder.decode(TaskItem.self, from: Data(json.utf8))
        )
    }
}
