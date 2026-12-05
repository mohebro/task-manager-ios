import SwiftUI

struct CreateTaskView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var onCreated: () -> Void

    @State private var title = ""
    @State private var status = TaskStatus.backlog
    @State private var assigneeID = ""
    @State private var errorMessage: String?
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Task") {
                    TextField("Title", text: $title)
                    Picker("Status", selection: $status) {
                        ForEach(TaskStatus.allCases, id: \.self) { status in
                            Text(status.displayName).tag(status)
                        }
                    }
                }

                Section("Assignee (optional)") {
                    TextField("User UUID", text: $assigneeID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text("Paste a user UUID, or leave empty. "
                        + "A user picker comes after GET /users lands (backend, Kian).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let message = errorMessage {
                    Section {
                        Text(message)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task { await save() }
                    } label: {
                        if isSaving {
                            ProgressView()
                        } else {
                            Text("Create task")
                        }
                    }
                    .disabled(
                        isSaving
                            || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
                }
            }
            .navigationTitle("New task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func save() async {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAssignee = assigneeID.trimmingCharacters(in: .whitespacesAndNewlines)
        let assigneeUUID: UUID?
        if trimmedAssignee.isEmpty {
            assigneeUUID = nil
        } else if let parsed = UUID(uuidString: trimmedAssignee) {
            assigneeUUID = parsed
        } else {
            errorMessage = "Assignee must be a valid UUID, or leave it empty."
            return
        }
        guard let token = await appState.token else {
            await appState.signOut()
            return
        }
        errorMessage = nil
        isSaving = true
        defer { isSaving = false }
        do {
            let client = await appState.client
            _ = try await client.createTask(
                token: token, title: trimmedTitle, status: status, assigneeID: assigneeUUID
            )
            onCreated()
            dismiss()
        } catch let error as APIError {
            if error == .unauthorized {
                await appState.signOut()
                return
            }
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
