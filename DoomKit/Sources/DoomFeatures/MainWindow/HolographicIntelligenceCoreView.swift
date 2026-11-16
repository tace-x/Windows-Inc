import SwiftUI
import DoomCore

/// A futuristic, cinematic holographic intelligence core rendered via pure SwiftUI Canvas and Shapes.
/// Features multiple dual-rotating concentric rings, radar scanning sweep, orbiting satellites,
/// and a pulsating quantum energy core with full Reduce Motion accessibility support.
@MainActor
public struct HolographicIntelligenceCoreView: View {
    public let diameter: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var rotationOuter: Double = 0
    @State private var rotationInner: Double = 0
    @State private var rotationScanner: Double = 0
    @State private var corePulse: CGFloat = 1.0
    @State private var satelliteAngle: Double = 0

    public init(diameter: CGFloat = 200) {
        self.diameter = diameter
    }

    public var body: some View {
        ZStack {
            // Ambient cyan halo behind core
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            DoomCyberTheme.electricCyan.opacity(0.18),
                            DoomCyberTheme.icyBlue.opacity(0.06),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: diameter * 0.1,
                        endRadius: diameter * 0.55
                    )
                )
                .frame(width: diameter * 1.25, height: diameter * 1.25)
                .blur(radius: 10)

            // Ring 1: Static Outer Coordinate Track with 4 Cardinal Brackets
            outerCoordinateTrack
                .frame(width: diameter, height: diameter)

            // Ring 2: Segmented Arc Ring (Rotates Clockwise)
            segmentedArcRing
                .frame(width: diameter * 0.88, height: diameter * 0.88)
                .rotationEffect(.degrees(reduceMotion ? 0 : rotationOuter))

            // Ring 3: Precision Degree Tick Ring (Rotates Counter-Clockwise)
            tickDialRing
                .frame(width: diameter * 0.74, height: diameter * 0.74)
                .rotationEffect(.degrees(reduceMotion ? 0 : -rotationInner))

            // Ring 4: Thin Orbital Satellite Track
            orbitalSatelliteRing
                .frame(width: diameter * 0.60, height: diameter * 0.60)
                .rotationEffect(.degrees(reduceMotion ? 45 : satelliteAngle))

            // Ring 5: Inner Holographic Scanner Sweep
            if !reduceMotion {
                radarSweepView
                    .frame(width: diameter * 0.62, height: diameter * 0.62)
                    .rotationEffect(.degrees(rotationScanner))
            }

            // Ring 6: Inner Geometric Aperture & Reticle
            innerReticleView
                .frame(width: diameter * 0.44, height: diameter * 0.44)
                .rotationEffect(.degrees(reduceMotion ? 0 : rotationInner * 0.5))

            // Centerpiece: Pulsating Quantum Energy Core
            quantumEnergyCore
                .frame(width: diameter * 0.28, height: diameter * 0.28)
                .scaleEffect(reduceMotion ? 1.0 : corePulse)
        }
        .frame(width: diameter, height: diameter)
        .onAppear {
            startAnimations()
        }
    }

    private func startAnimations() {
        guard !reduceMotion else { return }

        // Continuous outer ring rotation (30s)
        withAnimation(.linear(duration: 32).repeatForever(autoreverses: false)) {
            rotationOuter = 360
        }

        // Counter-rotating inner tick ring (24s)
        withAnimation(.linear(duration: 24).repeatForever(autoreverses: false)) {
            rotationInner = 360
        }

        // Radar scanner sweep (6s)
        withAnimation(.linear(duration: 6).repeatForever(autoreverses: false)) {
            rotationScanner = 360
        }

        // Orbiting satellites (16s)
        withAnimation(.linear(duration: 16).repeatForever(autoreverses: false)) {
            satelliteAngle = 360
        }

        // Pulsating quantum core breathing animation (2.4s)
        withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
            corePulse = 1.10
        }
    }

    // MARK: - Subcomponents

    /// Outer ring with subtle HUD degree markings
    private var outerCoordinateTrack: some View {
        ZStack {
            // Fine dashed outer circle
            Circle()
                .stroke(
                    DoomCyberTheme.electricCyan.opacity(0.25),
                    style: StrokeStyle(lineWidth: 1, dash: [4, 6])
                )

            // Cardinal Crosshairs (N, S, E, W marks)
            ForEach([0, 90, 180, 270], id: \.self) { deg in
                Rectangle()
                    .fill(DoomCyberTheme.electricCyan.opacity(0.7))
                    .frame(width: 1.5, height: 7)
                    .offset(y: -diameter / 2 + 3.5)
                    .rotationEffect(.degrees(Double(deg)))
            }

            // Tech Corner Accent Brackets
            TechCornerBracketShape(bracketLength: 12, bracketWidth: 1.5)
                .stroke(DoomCyberTheme.electricCyan.opacity(0.35), lineWidth: 1.5)
                .padding(-8)
        }
    }

    /// Segmented arcs with cyan glow
    private var segmentedArcRing: some View {
        ZStack {
            ForEach(0..<3) { i in
                Circle()
                    .trim(from: CGFloat(i) / 3.0 + 0.04, to: CGFloat(i + 1) / 3.0 - 0.04)
                    .stroke(
                        LinearGradient(
                            colors: [
                                DoomCyberTheme.electricCyan.opacity(0.85),
                                DoomCyberTheme.icyBlue.opacity(0.4)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                    )
            }
        }
    }

    /// Dial with 24 precision tick marks
    private var tickDialRing: some View {
        ZStack {
            Circle()
                .stroke(DoomCyberTheme.electricCyan.opacity(0.18), lineWidth: 1)

            ForEach(0..<24) { i in
                let isMajor = (i % 6 == 0)
                Rectangle()
                    .fill(isMajor ? DoomCyberTheme.electricCyan.opacity(0.85) : DoomCyberTheme.icyBlue.opacity(0.4))
                    .frame(width: isMajor ? 1.5 : 1, height: isMajor ? 6 : 3.5)
                    .offset(y: -(diameter * 0.74) / 2 + (isMajor ? 3 : 2))
                    .rotationEffect(.degrees(Double(i) * 15))
            }
        }
    }

    /// Orbital path with 2 orbiting satellite markers
    private var orbitalSatelliteRing: some View {
        ZStack {
            Circle()
                .stroke(
                    DoomCyberTheme.icyBlue.opacity(0.2),
                    style: StrokeStyle(lineWidth: 1, dash: [2, 4])
                )

            // Satellite Alpha
            Circle()
                .fill(DoomCyberTheme.electricCyan)
                .frame(width: 5, height: 5)
                .shadow(color: DoomCyberTheme.electricCyan, radius: 4)
                .offset(y: -(diameter * 0.60) / 2)

            // Satellite Beta (opposite side)
            Circle()
                .fill(DoomCyberTheme.icyBlue)
                .frame(width: 4, height: 4)
                .shadow(color: DoomCyberTheme.icyBlue, radius: 3)
                .offset(y: (diameter * 0.60) / 2)
        }
    }

    /// Radar/Sensor sweep effect
    private var radarSweepView: some View {
        Circle()
            .fill(
                AngularGradient(
                    gradient: Gradient(colors: [
                        Color.clear,
                        DoomCyberTheme.electricCyan.opacity(0.0),
                        DoomCyberTheme.electricCyan.opacity(0.15)
                    ]),
                    center: .center
                )
            )
            .clipShape(Circle())
    }

    /// Inner reticle and concentric geometry
    private var innerReticleView: some View {
        ZStack {
            Circle()
                .stroke(
                    DoomCyberTheme.electricCyan.opacity(0.45),
                    style: StrokeStyle(lineWidth: 1, dash: [6, 4])
                )

            // Diamond geometric reticle
            Rectangle()
                .stroke(DoomCyberTheme.electricCyan.opacity(0.35), lineWidth: 1)
                .frame(width: diameter * 0.26, height: diameter * 0.26)
                .rotationEffect(.degrees(45))
        }
    }

    /// The pulsating glowing central energy core
    private var quantumEnergyCore: some View {
        ZStack {
            // Outermost glowing aura
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            DoomCyberTheme.electricCyan.opacity(0.6),
                            DoomCyberTheme.icyBlue.opacity(0.25),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: diameter * 0.16
                    )
                )

            // Core sphere
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white,
                            DoomCyberTheme.electricCyan,
                            DoomCyberTheme.neonAzure
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: diameter * 0.08
                    )
                )
                .frame(width: diameter * 0.14, height: diameter * 0.14)
                .shadow(color: DoomCyberTheme.electricCyan, radius: 8)

            // High-contrast center core point
            Circle()
                .fill(Color.white)
                .frame(width: diameter * 0.04, height: diameter * 0.04)
        }
    }
}
