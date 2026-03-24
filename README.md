# VoiceType

macOS menu bar app that converts voice to text. Hold a key, speak, release — text is pasted into the focused field.

Uses [Groq](https://console.groq.com) Whisper API for transcription and LLaMA for cleanup. Free tier: ~1000 min/day.

## Requirements

- macOS 14.0 (Sonoma) or later
- Xcode 15+ (for building)
- Free [Groq API key](https://console.groq.com)

## Installation

### Build from source

```bash
git clone https://github.com/artem-faceout/VoiceType.git
cd VoiceType
xcodegen generate
xcodebuild -project VoiceType.xcodeproj -scheme VoiceType -configuration Release build
```

The built app will be at:
```
~/Library/Developer/Xcode/DerivedData/VoiceType-*/Build/Products/Release/VoiceType.app
```

Copy it to `/Applications/`:
```bash
cp -R ~/Library/Developer/Xcode/DerivedData/VoiceType-*/Build/Products/Release/VoiceType.app /Applications/
```

### Dependencies

[XcodeGen](https://github.com/yonaskolb/XcodeGen) is needed to generate the Xcode project:

```bash
brew install xcodegen
```

No Swift package dependencies — the app uses only system frameworks.

## Usage

1. Launch VoiceType — a microphone icon appears in the menu bar
2. Grant **Accessibility** and **Microphone** permissions when prompted
3. Click the menu bar icon → **Settings** → enter your Groq API key
4. **Hold fn key** for 1 second, then speak
5. **Release fn key** — audio is transcribed and pasted into the focused text field

## Permissions

| Permission | Why |
|---|---|
| Microphone | Recording voice input |
| Accessibility | Global hotkey detection (fn key) and paste simulation (Cmd+V) |

App Sandbox is disabled — required for `CGEventTap` and simulated keyboard events.

## How it works

1. `fn` key held → `CGEventTap` detects the flag change
2. `AVAudioEngine` records microphone audio
3. Audio sent to Groq Whisper API → raw transcript
4. Transcript sent to Groq LLaMA API → cleaned text (filler words removed)
5. Text placed on clipboard → simulated `Cmd+V` → previous clipboard restored

## Project structure

```
VoiceType/
├── App/
│   ├── VoiceTypeApp.swift        # @main, MenuBarExtra, Settings scene
│   └── AppDelegate.swift         # Recording flow orchestration
├── Core/
│   ├── HotkeyManager.swift       # CGEventTap, fn key detection
│   ├── AudioRecorder.swift       # AVAudioEngine recording
│   ├── GroqService.swift         # Whisper + LLaMA API
│   └── PasteManager.swift        # Clipboard + Cmd+V simulation
├── UI/
│   ├── StatusBarController.swift # SwiftUI MenuBarExtra menu
│   ├── OverlayWindow.swift       # Floating recording indicator
│   ├── OverlayView.swift         # Overlay SwiftUI content
│   └── SettingsView.swift        # Settings window
├── Models/
│   └── AppState.swift            # Observable app state
└── Resources/
    ├── Info.plist
    ├── VoiceType.entitlements
    └── Assets.xcassets
```

## License

MIT
