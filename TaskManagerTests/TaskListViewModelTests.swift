@testable import TaskManager
import XCTest

/// Tests for TaskListViewModel: reload/loadMore state, error mapping,
/// and the CancellationError case — a cancelled reload must show no
/// error and leave the list unchanged.
@MainActor
final class TaskListViewModelTests: XCTestCase {
    private func makeViewModel(service: StubTaskService) -> (TaskListViewModel, StubSession) {
        let session = StubSession(client: service)
        return (TaskListViewModel(session: session), session)
    }

    func testReloadLoadsTasks() async {
        let service = StubTaskService()
        let (viewModel, _) = makeViewModel(service: service)
        service.listHandler = { _ in [makeTask(title: "Task 0")] }

        await viewModel.reload()

        XCTAssertEqual(viewModel.tasks.count, 1)
        XCTAssertEqual(viewModel.tasks.first?.title, "Task 0")
        XCTAssertFalse(viewModel.canLoadMore)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(service.listCalls.count, 1)
        XCTAssertEqual(service.listCalls.first?.limit, APIClient.pageSize)
        XCTAssertEqual(service.listCalls.first?.offset, 0)
        XCTAssertEqual(service.listCalls.first?.token, "jwt-token")
    }

    func testReloadSetsCanLoadMoreWhenPageFull() async {
        let service = StubTaskService()
        let (viewModel, _) = makeViewModel(service: service)
        service.listHandler = { _ in (0 ..< APIClient.pageSize).map { makeTask(title: "Task \($0)") } }

        await viewModel.reload()

        XCTAssertEqual(viewModel.tasks.count, APIClient.pageSize)
        XCTAssertTrue(viewModel.canLoadMore)
    }

    func testReloadWithStatusFilterSendsStatus() async {
        let service = StubTaskService()
        let (viewModel, _) = makeViewModel(service: service)
        service.listHandler = { _ in [] }
        viewModel.selectedStatus = .doing

        await viewModel.reload()

        XCTAssertEqual(service.listCalls.first?.status, .doing)
    }

    func testReloadUnauthorizedSignsOut() async {
        let service = StubTaskService()
        let (viewModel, session) = makeViewModel(service: service)
        service.listHandler = { _ in throw APIError.unauthorized }

        await viewModel.reload()

        XCTAssertTrue(session.signOutCalled)
        XCTAssertTrue(viewModel.tasks.isEmpty)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isLoading)
    }

    func testReloadServerErrorShowsMessage() async {
        let service = StubTaskService()
        let (viewModel, session) = makeViewModel(service: service)
        service.listHandler = { _ in throw APIError.server(status: 500, message: "boom") }

        await viewModel.reload()

        XCTAssertEqual(viewModel.errorMessage, "boom")
        XCTAssertFalse(session.signOutCalled)
        XCTAssertFalse(viewModel.isLoading)
    }

    func testReloadWithoutTokenSignsOut() async {
        let service = StubTaskService()
        let (viewModel, session) = makeViewModel(service: service)
        service.listHandler = { _ in [makeTask()] }
        session.token = nil

        await viewModel.reload()

        XCTAssertTrue(session.signOutCalled)
        XCTAssertTrue(service.listCalls.isEmpty)
        XCTAssertTrue(viewModel.tasks.isEmpty)
    }

    func testReloadCancelledShowsNoError() async {
        let service = StubTaskService()
        let (viewModel, _) = makeViewModel(service: service)
        service.listHandler = { _ in throw CancellationError() }

        await viewModel.reload()

        XCTAssertTrue(viewModel.tasks.isEmpty)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isLoading)
    }

    func testLoadMoreAppendsTasks() async {
        let service = StubTaskService()
        let (viewModel, _) = makeViewModel(service: service)
        service.listHandler = { args in
            if args.offset == APIClient.pageSize {
                return [makeTask(title: "Task 20")]
            }
            return (0 ..< APIClient.pageSize).map { makeTask(title: "Task \($0)") }
        }

        await viewModel.reload()
        XCTAssertTrue(viewModel.canLoadMore)
        await viewModel.loadMore()

        XCTAssertEqual(service.listCalls.count, 2)
        XCTAssertEqual(service.listCalls.last?.offset, APIClient.pageSize)
        XCTAssertEqual(viewModel.tasks.count, APIClient.pageSize + 1)
        XCTAssertEqual(viewModel.tasks.last?.title, "Task 20")
        XCTAssertFalse(viewModel.canLoadMore)
        XCTAssertFalse(viewModel.isLoadingMore)
        XCTAssertNil(viewModel.errorMessage)
    }

    func testLoadMoreCancelledShowsNoError() async {
        let service = StubTaskService()
        let (viewModel, _) = makeViewModel(service: service)
        service.listHandler = { _ in (0 ..< APIClient.pageSize).map { makeTask(title: "Task \($0)") } }
        await viewModel.reload()
        XCTAssertEqual(viewModel.tasks.count, APIClient.pageSize)

        service.listHandler = { _ in throw CancellationError() }
        await viewModel.loadMore()

        XCTAssertEqual(viewModel.tasks.count, APIClient.pageSize)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isLoadingMore)
    }
}
