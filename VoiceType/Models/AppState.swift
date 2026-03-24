import Foundation
import Observation

enum RecordingState: Equatable {
    case idle
    case recording
    case processing
    case error(String)
}

@Observable
class AppState {
    var recordingState: RecordingState = .idle
    var groqAPIKey: String {
        didSet { UserDefaults.standard.set(groqAPIKey, forKey: "voicetype.groqAPIKey") }
    }
    var selectedLanguage: String {
        didSet { UserDefaults.standard.set(selectedLanguage, forKey: "voicetype.selectedLanguage") }
    }
    var enableLLMCleanup: Bool {
        didSet { UserDefaults.standard.set(enableLLMCleanup, forKey: "voicetype.enableLLMCleanup") }
    }
    var hotkey: String = "fn"
    var audioLevels: [Float] = []
    var lastTranscript: String = ""

    init() {
        self.groqAPIKey = UserDefaults.standard.string(forKey: "voicetype.groqAPIKey") ?? ""
        self.selectedLanguage = UserDefaults.standard.string(forKey: "voicetype.selectedLanguage") ?? "ru"
        self.enableLLMCleanup = UserDefaults.standard.object(forKey: "voicetype.enableLLMCleanup") as? Bool ?? true
    }
}
