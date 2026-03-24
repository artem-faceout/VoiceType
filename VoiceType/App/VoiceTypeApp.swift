import SwiftUI

@main
struct VoiceTypeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.openSettings) private var openSettings

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(appState: appDelegate.appState)
                .onAppear {
                    if appDelegate.appState.groqAPIKey.isEmpty {
                        openSettings()
                    }
                }
        } label: {
            Image(systemName: menuBarIcon)
        }

        Settings {
            SettingsView(appState: appDelegate.appState)
        }
    }

    private var menuBarIcon: String {
        switch appDelegate.appState.recordingState {
        case .idle: return "mic"
        case .recording: return "mic.fill"
        case .processing: return "waveform"
        case .error: return "mic.slash"
        }
    }
}
