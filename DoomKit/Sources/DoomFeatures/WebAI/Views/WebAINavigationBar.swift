#if canImport(WebKit) && canImport(AppKit)
import SwiftUI
import DoomCore

/// Compact navigation, loading, opacity, browser-fallback, and session-reset toolbar
/// shared across all embedded Web AI workspaces.
@MainActor
public struct WebAINavigationBar: View {
    @Bindable public var provider: BaseWebAIProvider
    public var currentTheme: AppTheme
    public var opacity: Double
    public var onOpacityChanged: ((Double) -> Void)?
    public var onOpenInBrowser: ((URL) -> Void)?

    @State private var isResetSessionConfirmationPresented: Bool = false

    public init(
        provider: BaseWebAIProvider,
        currentTheme: AppTheme,
        opacity: Double,
        onOpacityChanged: ((Double) -> Void)? = nil,
        onOpenInBrowser: ((URL) -> Void)? = nil
    ) {
        self.provider = provider
        self.currentTheme = currentTheme
        self.opacity = opacity
        self.onOpacityChanged = onOpacityChanged
        self.onOpenInBrowser = onOpenInBrowser
    }

    public var body: some View {
        HStack(spacing: 6) {
            // Browser history & reload controls
            HStack(spacing: 3) {
                toolbarIconButton(
                    systemName: "chevron.left",
                    accessibilityLabel: "Back",
                    helpText: "Go back",
                    isEnabled: provider.canGoBack
                ) {
                    provider.goBack()
                }

                toolbarIconButton(
                    systemName: "chevron.right",
                    accessibilityLabel: "Forward",
                    helpText: "Go forward",
                    isEnabled: provider.canGoForward
                ) {
                    provider.goForward()
                }

                toolbarIconButton(
                    systemName: provider.isLoading ? "xmark" : "arrow.clockwise",
                    accessibilityLabel: provider.isLoading ? "Stop loading" : "Reload",
                    helpText: provider.isLoading ? "Stop loading" : "Reload \(provider.descriptor.displayName)",
                    isEnabled: true
                ) {
                    if provider.isLoading {
                        provider.stopLoading()
                    } else {
                        provider.reload()
                    }
                }
            }

            // Provider host & auth/loading badge
            HStack(spacing: 5) {
                if provider.isLoading {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                } else {
                    Circle()
                        .fill(statusDotColor)
                        .frame(width: 6, height: 6)
                }

                Text(activeHostCaption)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                    .lineLimit(1)
                    .truncationMode(.middle)

                if let badge = provider.authenticationState.statusBadgeText {
                    Text(badge)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(badgeForegroundColor)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(badgeBackgroundColor)
                        .clipShape(Capsule())
                        .fixedSize()
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(DoomCarbonEmeraldTheme.card(for: currentTheme))
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 0.75)
            )
            .layoutPriority(-1)

            Spacer(minLength: 2)

            // Compact Opacity Control
            HStack(spacing: 4) {
                Button(action: {
                    onOpacityChanged?(1.0)
                }) {
                    Image(systemName: opacity <= 0.001 ? "circle.dashed" : (opacity < 1.0 ? "circle.lefthalf.filled" : "circle.fill"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Restore 100% opacity")
                .accessibilityLabel("Restore 100% opacity")

                Slider(
                    value: Binding(
                        get: { opacity },
                        set: { onOpacityChanged?($0) }
                    ),
                    in: 0.00...1.00
                )
                .controlSize(.mini)
                .frame(width: 48)
                .tint(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                .accessibilityLabel("Window Opacity")

                Button(action: {
                    onOpacityChanged?(1.0)
                }) {
                    Text("\(Int(round(opacity * 100)))%")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                        .frame(width: 30, alignment: .trailing)
                }
                .buttonStyle(.plain)
                .help("Restore 100% opacity")
            }

            // Open in Default Browser
            toolbarIconButton(
                systemName: "safari",
                accessibilityLabel: "Open \(provider.descriptor.displayName) in default browser",
                helpText: "Open \(provider.descriptor.displayName) in default browser",
                isEnabled: true
            ) {
                onOpenInBrowser?(provider.currentURL)
            }

            // Session / Logout Controls
            Menu {
                Section("\(provider.descriptor.displayName) Session") {
                    Button(action: { provider.loadHome() }) {
                        Label("Go to \(provider.descriptor.hostDisplayName)", systemImage: "house")
                    }

                    Button(action: { onOpenInBrowser?(provider.descriptor.officialURL) }) {
                        Label("Open Official Site in Browser", systemImage: "safari")
                    }

                    Divider()

                    Button(role: .destructive, action: {
                        isResetSessionConfirmationPresented = true
                    }) {
                        Label("Log Out / Reset \(provider.descriptor.displayName) Session…", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                }
            } label: {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                    .frame(width: 24, height: 22)
                    .background(DoomCarbonEmeraldTheme.card(for: currentTheme))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 0.75)
                    )
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("\(provider.descriptor.displayName) session and logout controls")
            .accessibilityLabel("\(provider.descriptor.displayName) session controls")
            .confirmationDialog(
                "Reset \(provider.descriptor.displayName) Session?",
                isPresented: $isResetSessionConfirmationPresented,
                titleVisibility: .visible
            ) {
                Button("Log Out & Clear \(provider.descriptor.displayName) Data", role: .destructive) {
                    Task {
                        await provider.resetSession()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears cookies and website storage only for \(provider.descriptor.displayName). Other AI workspaces and \(BrandIdentity.appName) settings will remain untouched.")
            }
        }
        .padding(.horizontal, DoomTheme.Spacing.s)
        .padding(.vertical, 5)
        .background(DoomCarbonEmeraldTheme.bg(for: currentTheme))
        .overlay(
            Rectangle()
                .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))
                .frame(height: 1),
            alignment: .bottom
        )
    }

    private func toolbarIconButton(
        systemName: String,
        accessibilityLabel: String,
        helpText: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(
                    isEnabled
                        ? DoomCarbonEmeraldTheme.text(for: currentTheme)
                        : DoomCarbonEmeraldTheme.textMuted(for: currentTheme).opacity(0.45)
                )
                .frame(width: 22, height: 22)
                .background(DoomCarbonEmeraldTheme.card(for: currentTheme))
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 0.75)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .help(helpText)
        .accessibilityLabel(accessibilityLabel)
    }

    private var activeHostCaption: String {
        provider.currentURL.host() ?? provider.descriptor.hostDisplayName
    }

    private var statusDotColor: Color {
        switch provider.authenticationState {
        case .notLoaded, .loading:
            return DoomCarbonEmeraldTheme.textMuted(for: currentTheme)
        case .signingIn:
            return DoomCarbonEmeraldTheme.warning
        case .loaded:
            return DoomCarbonEmeraldTheme.emerald(for: currentTheme)
        case .compatibilityLimited:
            return DoomCarbonEmeraldTheme.warning
        case .failed:
            return DoomCarbonEmeraldTheme.error
        }
    }

    private var badgeForegroundColor: Color {
        switch provider.authenticationState {
        case .compatibilityLimited, .signingIn:
            return DoomCarbonEmeraldTheme.warning
        case .failed:
            return DoomCarbonEmeraldTheme.error
        default:
            return DoomCarbonEmeraldTheme.textSec(for: currentTheme)
        }
    }

    private var badgeBackgroundColor: Color {
        badgeForegroundColor.opacity(0.14)
    }
}
#endif
