import SwiftUI

struct OverlayView: View {
    var appState: AppState

    var body: some View {
        HStack(spacing: 12) {
            switch appState.recordingState {
            case .recording:
                RecordingIndicator()
                Text("Recording...")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
                WaveformBars(levels: appState.audioLevels)

            case .processing:
                ProgressView()
                    .scaleEffect(0.7)
                    .colorScheme(.dark)
                Text("Processing...")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)

            case .error(let msg):
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.yellow)
                Text(msg)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(1)

            case .idle:
                EmptyView()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 28)
                .fill(Color.black.opacity(0.8))
        )
    }
}

struct RecordingIndicator: View {
    @State private var isPulsing = false

    var body: some View {
        Circle()
            .fill(Color.red)
            .frame(width: 10, height: 10)
            .scaleEffect(isPulsing ? 1.3 : 1.0)
            .opacity(isPulsing ? 0.7 : 1.0)
            .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: isPulsing)
            .onAppear { isPulsing = true }
    }
}

struct WaveformBars: View {
    var levels: [Float]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { index in
                let level = index < levels.count ? CGFloat(levels[index]) : 0.05
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.white.opacity(0.8))
                    .frame(width: 3, height: max(4, min(24, level * 120)))
                    .animation(.easeInOut(duration: 0.1), value: level)
            }
        }
    }
}
