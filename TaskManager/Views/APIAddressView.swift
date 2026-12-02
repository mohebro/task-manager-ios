import SwiftUI

struct APIAddressView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var address = APIConfig.storedBaseURLString
    @State private var validationError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("API address", text: $address)
                        .textContentType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    Text("Example: http://localhost:8080 — or the Suz address, like http://192.168.1.10:8080.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let validationError = validationError {
                    Section {
                        Text(validationError)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button("Save") {
                        save()
                    }
                    .disabled(address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .navigationTitle("API address")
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

    private func save() {
        if APIConfig.isValidBaseURL(address) {
            APIConfig.storedBaseURLString = address
            Task { await appState.refreshClient() }
            dismiss()
        } else {
            validationError = "Enter a valid http or https address, for example http://localhost:8080."
        }
    }
}
