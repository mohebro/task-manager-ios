import Combine
import Foundation

/// State and saving logic for the create-task form, extracted from
/// CreateTaskView so it can be unit-tested. `save()` reports whether
/// the task was created; the view dismisses on success.
@MainActor
final class CreateTaskViewModel: ObservableObject {
    @Published var title = ""
    @Published var status = TaskStatus.backlog
    @Published var assigneeID = ""
    @Published private(set) var errorMessage: String?
    @Published private(set) var isSaving = false

    private let session: SessionProviding

    init(session: SessionProviding) {
        self.session = session
    }

    var canSave: Bool {
        !isSaving && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func save() async -> Bool {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAssignee = assigneeID.trimmingCharacters(in: .whitespacesAndNewlines)
        let assigneeUUID: UUID?
        if trimmedAssignee.isEmpty {
            assigneeUUID = nil
        } else if let parsed = UUID(uuidString: trimmedAssignee) {
            assigneeUUID = parsed
        } else {
            errorMessage = "Assignee must be a valid UUID, or leave it empty."
            return false
        }
        guard let token = session.token else {
            session.signOut()
            return false
        }
        errorMessage = nil
        isSaving = true
        defer { isSaving = false }
        do {
            _ = try await session.client.createTask(
                token: token, title: trimmedTitle, status: status, assigneeID: assigneeUUID
            )
            return true
        } catch is CancellationError {
            // The save was cancelled (form dismissed mid-save): not a
            // failure, so it shows no error.
            return false
        } catch let error as APIError {
            if error == .unauthorized {
                session.signOut()
                return false
            }
            errorMessage = error.localizedDescription
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
