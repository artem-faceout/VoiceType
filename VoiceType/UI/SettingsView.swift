import SwiftUI

struct SettingsView: View {
    @State var appState: AppState
    @State private var showAPIKey = false
    @State private var testResult: String?
    @State private var isTesting = false

    var body: some View {
        Form {
            Section("API Configuration") {
                HStack {
                    if showAPIKey {
                        TextField("Groq API Key", text: $appState.groqAPIKey)
                            .textFieldStyle(.roundedBorder)
                    } else {
                        SecureField("Groq API Key", text: $appState.groqAPIKey)
                            .textFieldStyle(.roundedBorder)
                    }
                    Button(showAPIKey ? "Hide" : "Show") {
                        showAPIKey.toggle()
                    }
                    .buttonStyle(.borderless)
                }

                HStack {
                    Button("Test Connection") {
                        testConnection()
                    }
                    .disabled(appState.groqAPIKey.isEmpty || isTesting)

                    if isTesting {
                        ProgressView()
                            .scaleEffect(0.6)
                    }

                    if let result = testResult {
                        Text(result)
                            .font(.caption)
                            .foregroundColor(result.contains("✓") ? .green : .red)
                    }
                }

                Link("Get free API key →", destination: URL(string: "https://console.groq.com")!)
                    .font(.caption)
            }

            Section("Transcription") {
                Picker("Language", selection: $appState.selectedLanguage) {
                    Text("Russian").tag("ru")
                    Text("English").tag("en")
                    Text("Auto-detect").tag("auto")
                }

                Toggle("Enable LLM cleanup", isOn: $appState.enableLLMCleanup)
            }

            Section("Hotkey") {
                HStack {
                    Text("Current hotkey:")
                    Text("fn key")
                        .foregroundColor(.secondary)
                }
            }

            Section("About") {
                Text("VoiceType v1.0.0")
                    .foregroundColor(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 400, height: 350)
    }

    private func testConnection() {
        isTesting = true
        testResult = nil

        Task {
            do {
                let groq = GroqService(apiKey: appState.groqAPIKey)
                _ = try await groq.cleanupTranscript("test")
                await MainActor.run {
                    testResult = "✓ Connected"
                    isTesting = false
                }
            } catch {
                await MainActor.run {
                    testResult = "✗ \(error.localizedDescription)"
                    isTesting = false
                }
            }
        }
    }
}
