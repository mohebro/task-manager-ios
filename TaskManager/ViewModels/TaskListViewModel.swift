import Combine
import Foundation

/// State and loading logic for the task list, extracted from
/// TaskListView so it can be unit-tested (reload/loadMore, including
/// the cancellation case). The view stays thin: it renders this state
/// and forwards user actions.
@MainActor
final class TaskListViewModel: ObservableObject {
    @Published private(set) var tasks: [TaskItem] = []
    @Published var selectedStatus: TaskStatus?
    @Published private(set) var isLoading = false
    @Published private(set) var isLoadingMore = false
    @Published private(set) var canLoadMore = false
    @Published private(set) var errorMessage: String?

    private let session: SessionProviding

    init(session: SessionProviding) {
        self.session = session
    }

    func reload() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        guard let token = session.token else {
            session.signOut()
            return
        }
        do {
            let fetched = try await session.client.listTasks(
                token: token, status: selectedStatus,
                limit: APIClient.pageSize, offset: 0
            )
            tasks = fetched
            canLoadMore = fetched.count == APIClient.pageSize
        } catch is CancellationError {
            // The reload was superseded (filter changed, pull-to-refresh
            // while one was in flight, view gone): a cancelled reload is
            // not a failure, so it shows no error.
        } catch let error as APIError {
            handle(error)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadMore() async {
        guard let token = session.token else {
            session.signOut()
            return
        }
        isLoadingMore = true
        defer { isLoadingMore = false }
        do {
            let fetched = try await session.client.listTasks(
                token: token, status: selectedStatus,
                limit: APIClient.pageSize, offset: tasks.count
            )
            tasks.append(contentsOf: fetched)
            canLoadMore = fetched.count == APIClient.pageSize
        } catch is CancellationError {
            // Same as reload: a cancelled page is not a failure.
        } catch let error as APIError {
            handle(error)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func handle(_ error: APIError) {
        if error == .unauthorized {
            session.signOut()
            return
        }
        errorMessage = error.localizedDescription
    }
}
