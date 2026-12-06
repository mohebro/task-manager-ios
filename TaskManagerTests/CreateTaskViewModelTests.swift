@testable import TaskManager
import XCTest

/// Tests for CreateTaskViewModel: saving, validation, error mapping,
/// and the CancellationError case — a cancelled save must show no
/// error and leave the form as it was.
@MainActor
final class CreateTaskViewModelTests: XCTestCase {
    private func makeViewModel(service: StubTaskService) -> (CreateTaskViewModel, StubSession) {
        let session = StubSession(client: service)
        return (CreateTaskViewModel(session: session), session)
    }

    func testSaveCreatesTask() async {
        let service = StubTaskService()
        let (viewModel, _) = makeViewModel(service: service)
        service.createHandler = { _, _, _, _ in makeTask(title: "New task", status: .todo) }
        viewModel.title = "  New task  "
        viewModel.status = .todo

        let saved = await viewModel.save()

        XCTAssertTrue(saved)
        XCTAssertFalse(viewModel.isSaving)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(service.createCalls.count, 1)
        XCTAssertEqual(service.createCalls.first?.title, "New task")
        XCTAssertEqual(service.createCalls.first?.status, .todo)
        XCTAssertNil(service.createCalls.first?.assigneeID)
    }

    func testSaveInvalidAssigneeUUID() async {
        let service = StubTaskService()
        let (viewModel, _) = makeViewModel(service: service)
        service.createHandler = { _, _, _, _ in makeTask() }
        viewModel.title = "New task"
        viewModel.assigneeID = "not-a-uuid"

        let saved = await viewModel.save()

        XCTAssertFalse(saved)
        XCTAssertEqual(viewModel.errorMessage, "Assignee must be a valid UUID, or leave it empty.")
        XCTAssertTrue(service.createCalls.isEmpty)
        XCTAssertFalse(viewModel.isSaving)
    }

    func testSaveServerError() async {
        let service = StubTaskService()
        let (viewModel, session) = makeViewModel(service: service)
        service.createHandler = { _, _, _, _ in
            throw APIError.server(status: 400, message: "title is required")
        }
        viewModel.title = "New task"

        let saved = await viewModel.save()

        XCTAssertFalse(saved)
        XCTAssertEqual(viewModel.errorMessage, "title is required")
        XCTAssertFalse(session.signOutCalled)
        XCTAssertFalse(viewModel.isSaving)
    }

    func testSaveUnauthorizedSignsOut() async {
        let service = StubTaskService()
        let (viewModel, session) = makeViewModel(service: service)
        service.createHandler = { _, _, _, _ in throw APIError.unauthorized }
        viewModel.title = "New task"

        let saved = await viewModel.save()

        XCTAssertFalse(saved)
        XCTAssertTrue(session.signOutCalled)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isSaving)
    }

    func testSaveWithoutTokenSignsOut() async {
        let service = StubTaskService()
        let (viewModel, session) = makeViewModel(service: service)
        service.createHandler = { _, _, _, _ in makeTask() }
        viewModel.title = "New task"
        session.token = nil

        let saved = await viewModel.save()

        XCTAssertFalse(saved)
        XCTAssertTrue(session.signOutCalled)
        XCTAssertTrue(service.createCalls.isEmpty)
    }

    func testSaveCancelledShowsNoError() async {
        let service = StubTaskService()
        let (viewModel, _) = makeViewModel(service: service)
        service.createHandler = { _, _, _, _ in throw CancellationError() }
        viewModel.title = "New task"

        let saved = await viewModel.save()

        XCTAssertFalse(saved)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isSaving)
    }

    func testCanSaveRequiresTitle() {
        let (viewModel, _) = makeViewModel(service: StubTaskService())
        XCTAssertFalse(viewModel.canSave)
        viewModel.title = "   "
        XCTAssertFalse(viewModel.canSave)
        viewModel.title = "New task"
        XCTAssertTrue(viewModel.canSave)
    }
}
