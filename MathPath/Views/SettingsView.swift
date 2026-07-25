import SwiftUI

/// User-facing settings screen.
///
/// Lets the user enter an NVIDIA NIM API key, store it securely in the
/// iOS Keychain via `KeychainManager.saveKey`, and remove it via
/// `KeychainManager.deleteKey`. The plaintext key never appears in the
/// UI; the screen only shows whether a key is currently configured.
///
/// The key is only ever persisted through `KeychainManager.saveKey`. It
/// is not written to UserDefaults, SwiftData, files, or the repository.
struct SettingsView: View {
    @State private var keyInput: String = ""
    @State private var hasKey: Bool = false
    @State private var feedback: Feedback? = nil

    private enum Feedback: Equatable {
        case saved
        case removed
        case failure(String)
    }

    var body: some View {
        NavigationStack {
            Form {
                statusSection
                entrySection
                if let feedback {
                    Section { feedbackRow(feedback) }
                }
                aboutSection
            }
            .navigationTitle("Settings")
            .onAppear { refreshKeyState() }
        }
    }

    private var statusSection: some View {
        Section {
            if hasKey {
                Label("API key configured", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            } else {
                Label {
                    Text("Not configured — AI features (free-response marking, tutor chat, AI-generated questions) will be unavailable until you add your NVIDIA NIM API key.")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
        } header: {
            Text("NVIDIA NIM")
        } footer: {
            Text("Your API key is stored only in the iOS Keychain on this device. It is used at runtime to call the NVIDIA NIM chat-completions endpoint. It is never logged, written to files, or sent to GitHub.")
        }
    }

    private var entrySection: some View {
        Section("API Key") {
            SecureField("Paste your NVIDIA NIM API key", text: $keyInput)
                .textContentType(.password)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .onSubmit(saveKey)

            Button {
                saveKey()
            } label: {
                Text(hasKey ? "Replace API key" : "Save API key")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(trimmedInput.isEmpty)

            if hasKey {
                Button("Remove API key", role: .destructive) {
                    removeKey()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var aboutSection: some View {
        Section("About") {
            HStack {
                Image(systemName: "lock.fill")
                    .foregroundStyle(.secondary)
                Text("Keys are stored with iOS Keychain accessibility")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Image(systemName: "wifi")
                    .foregroundStyle(.secondary)
                Text("Network calls go to https://integrate.api.nvidia.com/v1/chat/completions")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
    }

    private var trimmedInput: String {
        keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @ViewBuilder
    private func feedbackRow(_ feedback: Feedback) -> some View {
        switch feedback {
        case .saved:
            Label("API key saved.", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .removed:
            Label("API key removed.", systemImage: "trash.fill")
                .foregroundStyle(.secondary)
        case .failure(let message):
            Label(message, systemImage: "xmark.octagon.fill")
                .foregroundStyle(.red)
        }
    }

    private func refreshKeyState() {
        hasKey = KeychainManager.hasKey()
        // Never preload the plaintext key into the input.
        keyInput = ""
    }

    private func saveKey() {
        let trimmed = trimmedInput
        guard !trimmed.isEmpty else {
            feedback = .failure("Please enter a non-empty API key.")
            return
        }
        do {
            try KeychainManager.saveKey(trimmed)
            hasKey = KeychainManager.hasKey()
            keyInput = ""
            feedback = .saved
        } catch {
            feedback = .failure("Could not save API key. Please try again.")
        }
    }

    private func removeKey() {
        do {
            try KeychainManager.deleteKey()
            hasKey = KeychainManager.hasKey()
            keyInput = ""
            feedback = .removed
        } catch {
            feedback = .failure("Could not remove API key. Please try again.")
        }
    }
}
