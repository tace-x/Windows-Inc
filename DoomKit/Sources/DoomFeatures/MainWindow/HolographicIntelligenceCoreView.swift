import SwiftUI
import DoomCore

/// Pure SwiftUI rendered Holographic Intelligence Core matching the cinematic reference.
/// Features mechanical turbine aperture teeth, rotating concentric rings, anamorphic lens flares,
/// and perspective 3D holographic floor pedestal rings.
@MainActor
public struct HolographicIntelligenceCoreView: View {
    public let diameter: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var rotationOuter: Double = 0
    @State private var rotationTeeth: Double = 0
    @State private var rotationInner: Double = 0
    @State private var corePulse: CGFloat = 1.0

    public init(diameter: CGFloat = 170) {
        self.diameter = diameter
    }

    public var body: some View {
        ZStack {
            // 1. Perspective 3D Holographic Pedestal Floor Rings (beneath core)
            pedestalFloorRings
                .offset(y: diameter * 0.38)

            // 2. Ambient Cyan Volumetric Halo behind core
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            DoomCyberTheme.electricCyan.opacity(0.35),
                            DoomCyberTheme.neonAzure.opacity(0.12),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: diameter * 0.1,
                        endRadius: diameter * 0.65
                    )
                )
                .frame(width: diameter * 1.3, height: diameter * 1.3)
                .blur(radius: 12)

            // 3. Outer Neon Cyan Ring with Cardinal Accents
            outerRingView
                .frame(width: diameter, height: diameter)
                .rotationEffect(.degrees(reduceMotion ? 0 : rotationOuter))

            // 4. Mechanical Turbine Segment Teeth (Clockwise Rotation)
            turbineTeethRing(teethCount: 14)
                .frame(width: diameter * 0.88, height: diameter * 0.88)
                .rotationEffect(.degrees(reduceMotion ? 0 : rotationTeeth))

            // 5. Precision Tick Dial & Radial Iris Ribs (Counter-Clockwise Rotation)
            innerIrisDial
                .frame(width: diameter * 0.64, height: diameter * 0.64)
                .rotationEffect(.degrees(reduceMotion ? 0 : -rotationInner))

            // 6. Blazing Quantum Energy Core with Anamorphic Lens Flare
            quantumCoreWithFlare
                .frame(width: diameter * 0.36, height: diameter * 0.36)
                .scaleEffect(reduceMotion ? 1.0 : corePulse)
        }
        .frame(width: diameter * 1.6, height: diameter * 1.25)
        .onAppear {
            startAnimations()
        }
    }

    private func startAnimations() {
        guard !reduceMotion else { return }

        withAnimation(.linear(duration: 40).repeatForever(autoreverses: false)) {
            rotationOuter = 360
        }
        withAnimation(.linear(duration: 28).repeatForever(autoreverses: false)) {
            rotationTeeth = 360
        }
        withAnimation(.linear(duration: 18).repeatForever(autoreverses: false)) {
            rotationInner = 360
        }
        withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
            corePulse = 1.08
        }
    }

    // MARK: - Subcomponents

    /// 3D perspective floor pedestal ellipses
    private var pedestalFloorRings: some View {
        ZStack {
            // Outermost pedestal ellipse
            Ellipse()
                .stroke(
                    LinearGradient(
                        colors: [
                            DoomCyberTheme.electricCyan.opacity(0.0),
                            DoomCyberTheme.electricCyan.opacity(0.45),
                            DoomCyberTheme.electricCyan.opacity(0.15)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.5
                )
                .frame(width: diameter * 1.9, height: diameter * 0.42)

            // Middle pedestal ellipse
            Ellipse()
                .stroke(
                    DoomCyberTheme.electricCyan.opacity(0.35),
                    style: StrokeStyle(lineWidth: 1.2, dash: [4, 5])
                )
                .frame(width: diameter * 1.45, height: diameter * 0.30)

            // Inner pedestal ellipse
            Ellipse()
                .stroke(
                    DoomCyberTheme.electricCyan.opacity(0.6),
                    lineWidth: 1.5
                )
                .frame(width: diameter * 1.05, height: diameter * 0.20)
                .shadow(color: DoomCyberTheme.electricCyan.opacity(0.4), radius: 6)
        }
    }

    /// Outer ring with tick marks and neon cyan edge
    private var outerRingView: some View {
        ZStack {
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [
                            DoomCyberTheme.electricCyan,
                            DoomCyberTheme.icyBlue.opacity(0.5),
                            DoomCyberTheme.electricCyan
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2
                )
                .shadow(color: DoomCyberTheme.electricCyan.opacity(0.6), radius: 6)

            // Cardinal notch brackets
            ForEach([0, 90, 180, 270], id: \.self) { deg in
                Rectangle()
                    .fill(Color.white)
                    .frame(width: 2, height: 8)
                    .offset(y: -diameter / 2 + 4)
                    .rotationEffect(.degrees(Double(deg)))
            }
        }
    }

    /// Mechanical turbine teeth ring (14 segmented trapezoidal blocks)
    private func turbineTeethRing(teethCount: Int) -> some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = size.width / 2
            let toothLength: CGFloat = radius * 0.24
            let innerR = radius - toothLength
            let angleStep = (2 * .pi) / Double(teethCount)
            let halfSpan = angleStep * 0.36

            for i in 0..<teethCount {
                let angle = Double(i) * angleStep
                var path = Path()

                let p1 = CGPoint(
                    x: center.x + CGFloat(cos(angle - halfSpan)) * innerR,
                    y: center.y + CGFloat(sin(angle - halfSpan)) * innerR
                )
                let p2 = CGPoint(
                    x: center.x + CGFloat(cos(angle - halfSpan * 0.85)) * radius,
                    y: center.y + CGFloat(sin(angle - halfSpan * 0.85)) * radius
                )
                let p3 = CGPoint(
                    x: center.x + CGFloat(cos(angle + halfSpan * 0.85)) * radius,
                    y: center.y + CGFloat(sin(angle + halfSpan * 0.85)) * radius
                )
                let p4 = CGPoint(
                    x: center.x + CGFloat(cos(angle + halfSpan)) * innerR,
                    y: center.y + CGFloat(sin(angle + halfSpan)) * innerR
                )

                path.move(to: p1)
                path.addLine(to: p2)
                path.addLine(to: p3)
                path.addLine(to: p4)
                path.closeSubpath()

                // Fill block with radiant electric cyan gradient
                context.fill(path, with: .linearGradient(
                    Gradient(colors: [
                        DoomCyberTheme.electricCyan,
                        DoomCyberTheme.icyBlue.opacity(0.85),
                        Color(red: 0.05, green: 0.15, blue: 0.3)
                    ]),
                    startPoint: p1,
                    endPoint: p3
                ))

                // Block stroke outline
                context.stroke(path, with: .color(Color.white.opacity(0.85)), lineWidth: 1)
            }
        }
        .shadow(color: DoomCyberTheme.electricCyan.opacity(0.4), radius: 5)
    }

    /// Inner iris dial with ticks and radial ribs
    private var innerIrisDial: some View {
        ZStack {
            Circle()
                .stroke(DoomCyberTheme.electricCyan.opacity(0.8), lineWidth: 1.5)

            // Precision tick marks
            ForEach(0..<24) { i in
                let isMajor = (i % 6 == 0)
                Rectangle()
                    .fill(isMajor ? Color.white : DoomCyberTheme.electricCyan.opacity(0.6))
                    .frame(width: isMajor ? 1.5 : 1, height: isMajor ? 6 : 3)
                    .offset(y: -(diameter * 0.64) / 2 + 3)
                    .rotationEffect(.degrees(Double(i) * 15))
            }

            // Inner dashed circle
            Circle()
                .stroke(
                    DoomCyberTheme.icyBlue.opacity(0.5),
                    style: StrokeStyle(lineWidth: 1, dash: [3, 4])
                )
                .frame(width: diameter * 0.44, height: diameter * 0.44)
        }
    }

    /// Quantum core with horizontal anamorphic lens flare
    private var quantumCoreWithFlare: some View {
        ZStack {
            // Horizontal anamorphic flare streak
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.clear,
                            DoomCyberTheme.electricCyan.opacity(0.8),
                            Color.white,
                            DoomCyberTheme.electricCyan.opacity(0.8),
                            Color.clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: diameter * 1.1, height: 2.5)
                .blur(radius: 1)

            // Outer spherical aura
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.white,
                            DoomCyberTheme.electricCyan,
                            DoomCyberTheme.neonAzure,
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: diameter * 0.18
                    )
                )

            // High-intensity white energy center
            Circle()
                .fill(Color.white)
                .frame(width: diameter * 0.08, height: diameter * 0.08)
                .shadow(color: Color.white, radius: 8)
                .shadow(color: DoomCyberTheme.electricCyan, radius: 14)
        }
    }
}
