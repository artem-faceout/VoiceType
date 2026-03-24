import SwiftUI

struct MenuBarView: View {
    var appState: AppState

    var body: some View {
        Text(statusText)
            .foregroundColor(.secondary)

        Divider()

        Button(transcriptText) {
            guard !appState.lastTranscript.isEmpty else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(appState.lastTranscript, forType: .string)
        }
        .disabled(appState.lastTranscript.isEmpty)

        Divider()

        SettingsLink {
            Text("Settings...")
        }
        .keyboardShortcut(",", modifiers: .command)

        Button("Quit VoiceType") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
    }

    private var statusText: String {
        switch appState.recordingState {
        case .idle: return "Ready"
        case .recording: return "Recording..."
        case .processing: return "Processing..."
        case .error(let msg): return "Error: \(msg)"
        }
    }

    private var transcriptText: String {
        guard !appState.lastTranscript.isEmpty else {
            return "No transcripts yet"
        }
        let truncated = appState.lastTranscript.prefix(40)
        return "Last: \(truncated)\(appState.lastTranscript.count > 40 ? "..." : "")"
    }
}
