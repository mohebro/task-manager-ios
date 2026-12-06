import SwiftUI

struct CreateTaskView: View {
    @StateObject private var viewModel: CreateTaskViewModel
    @Environment(\.dismiss) private var dismiss

    var onCreated: () -> Void

    init(session: SessionProviding, onCreated: @escaping () -> Void) {
        _viewModel = StateObject(wrappedValue: CreateTaskViewModel(session: session))
        self.onCreated = onCreated
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Task") {
                    TextField("Title", text: $viewModel.title)
                    Picker("Status", selection: $viewModel.status) {
                        ForEach(TaskStatus.allCases, id: \.self) { status in
                            Text(status.displayName).tag(status)
                        }
                    }
                }

                Section("Assignee (optional)") {
                    TextField("User UUID", text: $viewModel.assigneeID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text("Paste a user UUID, or leave empty. "
                        + "A user picker comes after GET /users lands (backend, Kian).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let message = viewModel.errorMessage {
                    Section {
                        Text(message)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task {
                            if await viewModel.save() {
                                onCreated()
                                dismiss()
                            }
                        }
                    } label: {
                        if viewModel.isSaving {
                            ProgressView()
                        } else {
                            Text("Create task")
                        }
                    }
                    .disabled(!viewModel.canSave)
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
}
