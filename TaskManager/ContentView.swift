import SwiftUI

struct ContentView: View {
    @StateObject private var appState = AppState()

    var body: some View {
        Group {
            if appState.isSignedIn {
                TaskListView()
            } else {
                LoginView()
            }
        }
        .environmentObject(appState)
        .task {
            await appState.restoreSession()
        }
        .overlay {
            if appState.isRestoringSession {
                ProgressView()
            }
        }
    }
}
