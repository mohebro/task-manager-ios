import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var appState: AppState

    @State private var email = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var isLoading = false
    @State private var showingAPIAddress = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Sign in") {
                    TextField("Email", text: $email)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.emailAddress)
                    SecureField("Password", text: $password)
                        .textContentType(.password)
                }

                if let restoreError = appState.restoreError {
                    Section {
                        Text(restoreError)
                            .foregroundStyle(.red)
                    }
                }

                if let errorMessage = errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task { await signIn() }
                    } label: {
                        if isLoading {
                            ProgressView()
                        } else {
                            Text("Log in")
                        }
                    }
                    .disabled(isLoading || email.isEmpty || password.isEmpty)
                }

                Section("Server") {
                    LabeledContent("API address", value: APIConfig.storedBaseURLString)
                    Button("Change API address") {
                        showingAPIAddress = true
                    }
                }

                Section {
                    Text("No sign-up screen in stage 1. Register with POST /auth/register, then log in here.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Task Manager")
            .sheet(isPresented: $showingAPIAddress) {
                APIAddressView()
            }
        }
    }

    private func signIn() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            try await appState.signIn(email: email, password: password)
        } catch let error as APIError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
