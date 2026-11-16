import SwiftUI
import DoomCore

/// A holographic multi-layer sine wireframe wave and telemetry mesh visualizer
/// rendered using SwiftUI Canvas, matching the undulating cyan wave in the reference interface.
@MainActor
public struct HolographicWaveformView: View {
    public let height: CGFloat
    public let isTransmitting: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var wavePhase: Double = 0

    public init(height: CGFloat = 80, isTransmitting: Bool = true) {
        self.height = height
        self.isTransmitting = isTransmitting
    }

    public var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let midY = h * 0.75

            // Draw 3 layered undulating holographic wave contours
            for waveIndex in 0..<3 {
                let phaseShift = wavePhase + Double(waveIndex) * 0.85
                let amplitude = Double(h * (0.35 + CGFloat(waveIndex) * 0.12))
                let opacity = 0.85 - Double(waveIndex) * 0.22

                var wavePath = Path()
                let step: CGFloat = 3
                var x: CGFloat = 0

                while x <= w {
                    let normX = Double(x / w)
                    // Dual-peak wave modulation matching the reference visualizer
                    let envelope = sin(normX * .pi)
                    let sine = sin(normX * .pi * 4 + phaseShift) * 0.7 + sin(normX * .pi * 2 + phaseShift * 0.5) * 0.3
                    let y = midY - CGFloat(sine * envelope * amplitude)

                    if x == 0 {
                        wavePath.move(to: CGPoint(x: x, y: y))
                    } else {
                        wavePath.addLine(to: CGPoint(x: x, y: y))
                    }
                    x += step
                }

                // Stroke wave contour with radiant cyan gradient
                context.stroke(
                    wavePath,
                    with: .linearGradient(
                        Gradient(colors: [
                            DoomCyberTheme.electricCyan.opacity(opacity * 0.2),
                            DoomCyberTheme.electricCyan.opacity(opacity),
                            DoomCyberTheme.icyBlue.opacity(opacity * 0.8),
                            DoomCyberTheme.electricCyan.opacity(opacity * 0.2)
                        ]),
                        startPoint: CGPoint(x: 0, y: midY),
                        endPoint: CGPoint(x: w, y: midY)
                    ),
                    lineWidth: waveIndex == 0 ? 1.8 : 1.0
                )

                // Draw vertical grid ray lines from wave down to baseline for first wave
                if waveIndex == 0 {
                    let rayStep: CGFloat = 16
                    var rx: CGFloat = rayStep
                    while rx < w {
                        let normX = Double(rx / w)
                        let envelope = sin(normX * .pi)
                        let sine = sin(normX * .pi * 4 + phaseShift) * 0.7 + sin(normX * .pi * 2 + phaseShift * 0.5) * 0.3
                        let ry = midY - CGFloat(sine * envelope * amplitude)

                        var ray = Path()
                        ray.move(to: CGPoint(x: rx, y: ry))
                        ray.addLine(to: CGPoint(x: rx, y: h))

                        context.stroke(
                            ray,
                            with: .color(DoomCyberTheme.electricCyan.opacity(0.12 * envelope)),
                            lineWidth: 0.8
                        )
                        rx += rayStep
                    }
                }
            }
        }
        .frame(height: height)
        .onAppear {
            if !reduceMotion && isTransmitting {
                withAnimation(.linear(duration: 4.5).repeatForever(autoreverses: false)) {
                    wavePhase = .pi * 2
                }
            }
        }
    }
}
