import SwiftUI
import DoomCore

/// A high-performance organic emerald waveform visualizer rendered via SwiftUI Canvas.
/// Draws layered, undulating sine wave curves in emerald green (#00C878 / #00E58A),
/// matching the visual specification of the DOOM Overview dashboard.
@MainActor
public struct EmeraldWaveformView: View {
    public let height: CGFloat
    public let baselineRatio: CGFloat
    public let amplitudeScale: CGFloat
    public let waveCount: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        height: CGFloat = 80,
        baselineRatio: CGFloat = 0.5,
        amplitudeScale: CGFloat = 1.0,
        waveCount: Int = 3
    ) {
        self.height = height
        self.baselineRatio = baselineRatio
        self.amplitudeScale = amplitudeScale
        self.waveCount = waveCount
    }

    public var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate

            Canvas { context, size in
                let w = size.width
                let h = size.height
                let midY = h * baselineRatio

                // Layered emerald wave parameters (phase offset, frequency, amplitude, opacity, stroke width, speed)
                let layers: [(offset: Double, freq: Double, amp: CGFloat, color: Color, width: CGFloat, speed: Double)] = [
                    (0.0, 1.0, 22.0 * amplitudeScale, DoomCarbonEmeraldTheme.primaryEmerald, 1.6, 0.45),
                    (1.2, 1.35, 16.0 * amplitudeScale, DoomCarbonEmeraldTheme.brightEmerald.opacity(0.70), 1.2, 0.35),
                    (2.4, 0.85, 12.0 * amplitudeScale, DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.45), 1.0, 0.25),
                    (3.6, 1.5, 8.0 * amplitudeScale, DoomCarbonEmeraldTheme.brightEmerald.opacity(0.30), 0.8, 0.55)
                ]

                let effectiveCount = min(waveCount, layers.count)

                for i in 0..<effectiveCount {
                    let layer = layers[i]
                    let phaseShift = (time * layer.speed) + layer.offset

                    var wavePath = Path()
                    let step: CGFloat = 3
                    var x: CGFloat = 0

                    while x <= w {
                        let normX = Double(x / w)
                        // Bell envelope so waves are anchored gently at the outer card borders
                        let envelope = sin(normX * .pi)
                        let sine = sin(normX * .pi * 2.8 * layer.freq + phaseShift) * 0.72 +
                                   sin(normX * .pi * 1.6 * layer.freq + phaseShift * 0.45) * 0.28
                        let y = midY - CGFloat(sine) * CGFloat(envelope) * layer.amp

                        if x == 0 {
                            wavePath.move(to: CGPoint(x: x, y: y))
                        } else {
                            wavePath.addLine(to: CGPoint(x: x, y: y))
                        }
                        x += step
                    }

                    // Stroke with horizontal gradient fading at ends
                    context.stroke(
                        wavePath,
                        with: .linearGradient(
                            Gradient(colors: [
                                layer.color.opacity(0.05),
                                layer.color.opacity(0.85),
                                layer.color,
                                layer.color.opacity(0.85),
                                layer.color.opacity(0.05)
                            ]),
                            startPoint: CGPoint(x: 0, y: midY),
                            endPoint: CGPoint(x: w, y: midY)
                        ),
                        lineWidth: layer.width
                    )
                }
            }
        }
        .frame(height: height)
    }
}
