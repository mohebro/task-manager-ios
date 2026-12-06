import SwiftUI

struct ContentView: View {
    @StateObject private var appState: AppState

    init() {
        // AppState is @MainActor, so its init cannot run in this
        // non-isolated init directly; SwiftUI always builds views on
        // the main actor, so assumeIsolated is safe here.
        _appState = StateObject(wrappedValue: MainActor.assumeIsolated { AppState() })
    }

    var body: some View {
        Group {
            if appState.isSignedIn {
                TaskListView(session: appState)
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
