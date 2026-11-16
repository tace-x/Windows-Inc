import SwiftUI
import DoomCore

public enum DoomBrand {
    public static let name: String = "DOOM"
    public static let subtitle: String = "CYBER INTELLIGENCE SYSTEM"
    public static let systemVersion: String = "DOOM v1.0"
    public static let tagline: String = "CYBERNETIC INTELLIGENCE OS"
    public static let subheadline: String = "Autonomous Multi-Provider Neural Command System"
    public static let shortDescription: String = "DOOM is a native macOS cybernetic assistant and autonomous AI workspace."
    public static let copyright: String = "Independent Native macOS Engineering · DOOM v1.0"
    public static let logoImageName: String = "DoomLogo"
}

public struct DoomLogoView: View {
    public let size: CGFloat
    public let showGlow: Bool
    public let cornerRadius: CGFloat
    public let glowColor: Color

    @Environment(\.colorScheme) private var colorScheme

    public init(
        size: CGFloat = 40,
        showGlow: Bool = true,
        cornerRadius: CGFloat? = nil,
        glowColor: Color = Color(red: 0.0, green: 0.94, blue: 1.0)
    ) {
        self.size = size
        self.showGlow = showGlow
        self.cornerRadius = cornerRadius ?? (size * 0.22)
        self.glowColor = glowColor
    }

    public var body: some View {
        ZStack {
            if showGlow {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(glowColor.opacity(0.35))
                    .frame(width: size + 6, height: size + 6)
                    .blur(radius: 6)
            }

            #if canImport(AppKit)
            if let nsImage = NSImage(named: DoomBrand.logoImageName) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.35),
                                        glowColor.opacity(0.55),
                                        Color.black.opacity(0.30)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
            } else {
                proceduralLogoFallback
            }
            #else
            proceduralLogoFallback
            #endif
        }
        .frame(width: size, height: size)
    }

    private var proceduralLogoFallback: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.08, green: 0.12, blue: 0.28),
                            Color(red: 0.04, green: 0.05, blue: 0.10)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Inner cybernetic ring
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [
                            Color(red: 0.18, green: 0.80, blue: 0.44),
                            Color(red: 0.25, green: 0.55, blue: 0.95),
                            Color.white.opacity(0.8)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: size * 0.06
                )
                .frame(width: size * 0.58, height: size * 0.58)

            // Central apex node
            Circle()
                .fill(Color.white)
                .frame(width: size * 0.18, height: size * 0.18)
                .shadow(color: Color(red: 0.18, green: 0.80, blue: 0.44), radius: 3)
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(Color.white.opacity(0.2), lineWidth: 1)
        )
    }
}

public struct DoomStartupSequenceView: View {
    public let onFinished: () -> Void

    @State private var phase: Int = 0
    @State private var sweepOffset: CGFloat = -120
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(onFinished: @escaping () -> Void) {
        self.onFinished = onFinished
    }

    public var body: some View {
        ZStack {
            Color(red: 0.07, green: 0.07, blue: 0.08)
                .ignoresSafeArea()

            VStack(spacing: DoomTheme.Spacing.l) {
                Spacer()

                // Logo with emerald light sweep
                ZStack {
                    DoomLogoView(size: 88, showGlow: true)
                        .scaleEffect(phase >= 1 ? 1.0 : 0.85)
                        .opacity(phase >= 1 ? 1.0 : 0.0)

                    if phase >= 2 && !reduceMotion {
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.clear,
                                        Color(red: 0.18, green: 0.80, blue: 0.44).opacity(0.6),
                                        Color.white.opacity(0.9),
                                        Color.clear
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: 40, height: 90)
                            .rotationEffect(.degrees(25))
                            .offset(x: sweepOffset)
                            .blendMode(.screen)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                    }
                }

                VStack(spacing: DoomTheme.Spacing.xs) {
                    Text(DoomBrand.name)
                        .font(.system(size: 26, weight: .black, design: .monospaced))
                        .tracking(8.0)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.white, Color(red: 0.80, green: 0.85, blue: 0.90)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .opacity(phase >= 2 ? 1.0 : 0.0)

                    Text(DoomBrand.tagline)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(4.0)
                        .foregroundStyle(Color(red: 0.18, green: 0.80, blue: 0.44))
                        .opacity(phase >= 3 ? 1.0 : 0.0)

                    Text("INITIALIZING NEURAL CORE · READY")
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .tracking(2.0)
                        .foregroundStyle(Color.gray.opacity(0.8))
                        .opacity(phase >= 3 ? 1.0 : 0.0)
                }

                Spacer()

                // Skip button
                Button(action: onFinished) {
                    Text("SKIP")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(2.0)
                        .foregroundStyle(Color.gray)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.05))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.bottom, DoomTheme.Spacing.l)
                .opacity(phase >= 2 ? 1.0 : 0.0)
            }
        }
        .onTapGesture {
            onFinished()
        }
        .task {
            if reduceMotion {
                onFinished()
                return
            }

            withAnimation(.easeOut(duration: 0.35)) {
                phase = 1
            }

            try? await Task.sleep(nanoseconds: 300_000_000)
            withAnimation(.easeInOut(duration: 0.4)) {
                phase = 2
                sweepOffset = 120
            }

            try? await Task.sleep(nanoseconds: 350_000_000)
            withAnimation(.easeOut(duration: 0.35)) {
                phase = 3
            }

            try? await Task.sleep(nanoseconds: 600_000_000)
            withAnimation(.easeInOut(duration: 0.3)) {
                onFinished()
            }
        }
    }
}
