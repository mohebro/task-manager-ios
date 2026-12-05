import SwiftUI

struct TaskListView: View {
    @EnvironmentObject private var appState: AppState

    @State private var tasks: [TaskItem] = []
    @State private var selectedStatus: TaskStatus?
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var canLoadMore = false
    @State private var errorMessage: String?
    @State private var showingCreate = false
    @State private var showingAPIAddress = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Status", selection: $selectedStatus) {
                        Text("All statuses").tag(TaskStatus?.none)
                        ForEach(TaskStatus.allCases, id: \.self) { status in
                            Text(status.displayName).tag(TaskStatus?.some(status))
                        }
                    }
                }

                if let message = errorMessage {
                    Section {
                        Text(message)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    ForEach(tasks) { task in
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

                if tasks.isEmpty && !isLoading && errorMessage == nil {
                    Section {
                        Text("No tasks yet. Create the first one with +.")
                            .foregroundStyle(.secondary)
                    }
                }

                if canLoadMore {
                    Section {
                        Button {
                            Task { await loadMore() }
                        } label: {
                            if isLoadingMore {
                                ProgressView()
                            } else {
                                Text("Load more")
                            }
                        }
                        .disabled(isLoadingMore)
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
                            Task { await appState.signOut() }
                        }
                    } label: {
                        Label("More", systemImage: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showingCreate) {
                CreateTaskView(onCreated: {
                    Task { await reload() }
                })
            }
            .sheet(isPresented: $showingAPIAddress) {
                APIAddressView()
            }
            .task(id: selectedStatus) {
                await reload()
            }
            .refreshable {
                await reload()
            }
        }
    }

    private func reload() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        guard let token = await appState.token else {
            await appState.signOut()
            return
        }
        do {
            let client = await appState.client
            let fetched = try await client.listTasks(
                token: token, status: selectedStatus,
                limit: APIClient.pageSize, offset: 0
            )
            tasks = fetched
            canLoadMore = fetched.count == APIClient.pageSize
        } catch let error as APIError {
            await handle(error)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadMore() async {
        guard let token = await appState.token else {
            await appState.signOut()
            return
        }
        isLoadingMore = true
        defer { isLoadingMore = false }
        do {
            let client = await appState.client
            let fetched = try await client.listTasks(
                token: token, status: selectedStatus,
                limit: APIClient.pageSize, offset: tasks.count
            )
            tasks.append(contentsOf: fetched)
            canLoadMore = fetched.count == APIClient.pageSize
        } catch let error as APIError {
            await handle(error)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func handle(_ error: APIError) async {
        if error == .unauthorized {
            await appState.signOut()
            return
        }
        errorMessage = error.localizedDescription
    }
}
