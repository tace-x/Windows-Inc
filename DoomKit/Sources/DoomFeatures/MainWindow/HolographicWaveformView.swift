import SwiftUI
import DoomCore

/// An animated holographic waveform and telemetry data visualization component.
/// Displays an active frequency/audio data spectrum in electric cyan and icy blue,
/// respecting macOS Reduce Motion preferences.
@MainActor
public struct HolographicWaveformView: View {
    public let height: CGFloat
    public let isTransmitting: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var wavePhase: Double = 0

    public init(height: CGFloat = 36, isTransmitting: Bool = true) {
        self.height = height
        self.isTransmitting = isTransmitting
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(0..<28, id: \.self) { index in
                waveformBar(at: index)
            }
        }
        .frame(height: height)
        .onAppear {
            if !reduceMotion && isTransmitting {
                withAnimation(.linear(duration: 2.2).repeatForever(autoreverses: false)) {
                    wavePhase = .pi * 2
                }
            }
        }
    }

    private func waveformBar(at index: Int) -> some View {
        let normalizedIndex = Double(index) / 28.0
        // Compute sine-based dynamic height
        let wave = sin(normalizedIndex * .pi * 3 + wavePhase)
        let baseHeight: CGFloat = reduceMotion ? 14 : CGFloat(8 + 20 * abs(wave))

        return RoundedRectangle(cornerRadius: 1)
            .fill(
                LinearGradient(
                    colors: [
                        DoomCyberTheme.electricCyan,
                        DoomCyberTheme.icyBlue.opacity(0.8),
                        DoomCyberTheme.neonAzure.opacity(0.4)
                    ],
                    startPoint: .bottom,
                    endPoint: .top
                )
            )
            .frame(width: 2.5, height: max(4, min(height, baseHeight)))
            .shadow(color: DoomCyberTheme.electricCyan.opacity(0.3), radius: 2)
    }
}
