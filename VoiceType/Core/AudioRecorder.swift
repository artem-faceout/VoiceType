import Foundation
import AVFoundation
import Accelerate

class AudioRecorder {
    var onAudioLevel: ((Float) -> Void)?

    private var engine: AVAudioEngine?
    private var audioFile: AVAudioFile?
    private var recordingURL: URL?

    func startRecording() throws {
        let engine = AVAudioEngine()
        self.engine = engine

        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        print("[AudioRecorder] Recording format: \(format)")

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("voicetype_\(UUID().uuidString).wav")
        self.recordingURL = url

        let audioFile = try AVAudioFile(forWriting: url, settings: format.settings)
        self.audioFile = audioFile

        inputNode.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
            guard let self = self else { return }

            // Calculate RMS for waveform
            if let channelData = buffer.floatChannelData?[0] {
                let frameCount = UInt(buffer.frameLength)
                var rms: Float = 0
                vDSP_measqv(channelData, 1, &rms, frameCount)
                let level = sqrt(rms)
                DispatchQueue.main.async {
                    self.onAudioLevel?(level)
                }
            }

            // Write buffer directly — same format, no conversion needed
            do {
                try audioFile.write(from: buffer)
            } catch {
                print("[AudioRecorder] Write error: \(error)")
            }
        }

        engine.prepare()
        try engine.start()
        print("[AudioRecorder] Recording started")
    }

    func stopRecording() -> URL? {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        audioFile = nil

        let url = recordingURL
        recordingURL = nil
        print("[AudioRecorder] Recording stopped, file: \(url?.path ?? "nil")")
        return url
    }

    func discardRecording() {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        audioFile = nil

        if let url = recordingURL {
            try? FileManager.default.removeItem(at: url)
        }
        recordingURL = nil
    }
}
