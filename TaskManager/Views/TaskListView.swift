import SwiftUI

struct TaskListView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var viewModel: TaskListViewModel

    @State private var showingCreate = false
    @State private var showingAPIAddress = false

    init(session: SessionProviding) {
        _viewModel = StateObject(wrappedValue: TaskListViewModel(session: session))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Status", selection: $viewModel.selectedStatus) {
                        Text("All statuses").tag(TaskStatus?.none)
                        ForEach(TaskStatus.allCases, id: \.self) { status in
                            Text(status.displayName).tag(TaskStatus?.some(status))
                        }
                    }
                }

                if let message = viewModel.errorMessage {
                    Section {
                        Text(message)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    ForEach(viewModel.tasks) { task in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(task.title)
                                .font(.headline)
                            HStack {
                                Text(task.status.displayName)
                                    .font(.caption)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.accentColor.opacity(0.15))
                                    .clipShape(Capsule())
                                if let assigneeID = task.assigneeID {
                                    Text("Assignee: \(assigneeID.uuidString.prefix(8))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(task.createdAt, style: .date)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if viewModel.tasks.isEmpty && !viewModel.isLoading && viewModel.errorMessage == nil {
                    Section {
                        Text("No tasks yet. Create the first one with +.")
                            .foregroundStyle(.secondary)
                    }
                }

                if viewModel.canLoadMore {
                    Section {
                        Button {
                            Task { await viewModel.loadMore() }
                        } label: {
                            if viewModel.isLoadingMore {
                                ProgressView()
                            } else {
                                Text("Load more")
                            }
                        }
                        .disabled(viewModel.isLoadingMore)
                    }
                }
            }
            .navigationTitle("Tasks")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingCreate = true
                    } label: {
                        Label("New task", systemImage: "plus")
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu {
                        Button("API address") {
                            showingAPIAddress = true
                        }
                        Button("Log out", role: .destructive) {
                            appState.signOut()
                        }
                    } label: {
                        Label("More", systemImage: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showingCreate) {
                CreateTaskView(session: appState) {
                    Task { await viewModel.reload() }
                }
            }
            .sheet(isPresented: $showingAPIAddress) {
                APIAddressView()
            }
            .task(id: viewModel.selectedStatus) {
                await viewModel.reload()
            }
            .refreshable {
                await viewModel.reload()
            }
        }
    }
}
