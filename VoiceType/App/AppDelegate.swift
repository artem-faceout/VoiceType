import AppKit
import AVFoundation

class AppDelegate: NSObject, NSApplicationDelegate {
    let appState = AppState()
    var overlayWindow: OverlayWindow!
    var hotkeyManager: HotkeyManager!
    var audioRecorder: AudioRecorder!
    var pasteManager: PasteManager!
    private var recordingStartTime: Date?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        overlayWindow = OverlayWindow(appState: appState)

        hotkeyManager = HotkeyManager()
        hotkeyManager.onKeyDown = { [weak self] in self?.startRecording() }
        hotkeyManager.onKeyUp = { [weak self] in self?.stopRecording() }

        audioRecorder = AudioRecorder()
        audioRecorder.onAudioLevel = { [weak self] level in
            guard let self = self else { return }
            var levels = self.appState.audioLevels
            levels.append(level)
            if levels.count > 5 { levels.removeFirst(levels.count - 5) }
            self.appState.audioLevels = levels
        }

        pasteManager = PasteManager()

        checkPermissions()
        hotkeyManager.start()

        print("[AppDelegate] Launch complete. AXIsProcessTrusted=\(AXIsProcessTrusted())")
    }

    private func checkPermissions() {
        AVCaptureDevice.requestAccess(for: .audio) { granted in
            print("[AppDelegate] Microphone access: \(granted)")
        }

        if !AXIsProcessTrusted() {
            print("[AppDelegate] Accessibility not trusted, requesting...")
            hotkeyManager.requestAccessibilityPermission()
        } else {
            print("[AppDelegate] Accessibility already trusted")
        }
    }

    private func startRecording() {
        guard appState.recordingState == .idle else { return }
        guard !appState.groqAPIKey.isEmpty else {
            appState.recordingState = .error("Add API key in Settings")
            overlayWindow.showError()
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                self?.appState.recordingState = .idle
                self?.overlayWindow.hide()
            }
            return
        }

        do {
            try audioRecorder.startRecording()
            recordingStartTime = Date()
            appState.recordingState = .recording
            overlayWindow.show()
        } catch {
            appState.recordingState = .error("Microphone unavailable")
            overlayWindow.showError()
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                self?.appState.recordingState = .idle
                self?.overlayWindow.hide()
            }
        }
    }

    private func stopRecording() {
        guard appState.recordingState == .recording else { return }

        if let start = recordingStartTime, Date().timeIntervalSince(start) < 0.5 {
            audioRecorder.discardRecording()
            appState.recordingState = .error("Too short")
            overlayWindow.showError()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                self?.appState.recordingState = .idle
                self?.overlayWindow.hide()
            }
            return
        }

        guard let audioURL = audioRecorder.stopRecording() else {
            appState.recordingState = .idle
            overlayWindow.hide()
            return
        }

        appState.recordingState = .processing

        Task {
            do {
                let groq = GroqService(apiKey: appState.groqAPIKey)

                var text = try await groq.transcribe(
                    audioURL: audioURL,
                    language: appState.selectedLanguage
                )

                print(text)

                if appState.enableLLMCleanup && !text.trimmingCharacters(in: .whitespaces).isEmpty {
                    text = try await groq.cleanupTranscript(text)
                }

                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    await MainActor.run {
                        appState.recordingState = .idle
                        overlayWindow.hide()
                    }
                    try? FileManager.default.removeItem(at: audioURL)
                    return
                }

                await MainActor.run {
                    appState.lastTranscript = text
                    overlayWindow.hide()
                    appState.recordingState = .idle
                }

                try await Task.sleep(nanoseconds: 100_000_000)

                await MainActor.run {
                    pasteManager.paste(text)
                }

            } catch {
                await MainActor.run {
                    appState.recordingState = .error(error.localizedDescription)
                    overlayWindow.showError()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                        self?.appState.recordingState = .idle
                        self?.overlayWindow.hide()
                    }
                }
            }

            try? FileManager.default.removeItem(at: audioURL)
        }
    }
}
