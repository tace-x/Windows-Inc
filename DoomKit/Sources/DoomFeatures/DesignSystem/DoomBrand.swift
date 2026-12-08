import SwiftUI
import DoomCore

public enum DoomBrand {
    public static let name: String = BrandIdentity.appName
    public static let subtitle: String = BrandIdentity.subtitle
    public static let systemVersion: String = BrandIdentity.versionTag
    public static let tagline: String = BrandIdentity.tagline
    public static let subheadline: String = BrandIdentity.subheadline
    public static let shortDescription: String = BrandIdentity.shortDescription
    public static let copyright: String = BrandIdentity.copyright
    public static let logoImageName: String = BrandIdentity.logoImageName
}

public typealias BrandLogoView = DoomLogoView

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
            #if canImport(AppKit)
            if let nsImage = NSImage(named: DoomBrand.logoImageName) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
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
        Color.clear
            .frame(width: size, height: size)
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
