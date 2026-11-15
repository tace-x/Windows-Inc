#if canImport(WebKit) && canImport(AppKit)
import WebKit
import AppKit
import SwiftUI
import DoomCore

/// SwiftUI view hosting the genuine Google Gemini Web interface.
@MainActor
public struct GeminiWebView: View {
    @Bindable public var controller: GeminiWebController
    public var onOpenInSafari: (() -> Void)?
    public var onCopyHandoff: ((String) -> Void)?

    public init(
        controller: GeminiWebController,
        onOpenInSafari: (() -> Void)? = nil,
        onCopyHandoff: ((String) -> Void)? = nil
    ) {
        self.controller = controller
        self.onOpenInSafari = onOpenInSafari
        self.onCopyHandoff = onCopyHandoff
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Navigation Bar
            webNavigationToolbar

            // Loading Progress Bar
            if controller.isLoading {
                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(DoomTheme.accent)
                    .frame(height: 2)
            } else {
                Rectangle()
                    .fill(DoomTheme.steel.opacity(0.2))
                    .frame(height: 1)
            }

            // Handoff Banner (if selection text was transferred)
            if let handoffText = controller.pendingHandoffText {
                handoffBanner(text: handoffText)
            }

            // Web Content or Error State
            ZStack {
                WKWebViewRepresentable(controller: controller)

                if let error = controller.lastErrorMessage {
                    errorRecoveryOverlay(message: error)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DoomTheme.surface)
    }

    private func handoffBanner(text: String) -> some View {
        HStack(spacing: DoomTheme.Spacing.s) {
            Image(systemName: "sparkles")
                .foregroundStyle(DoomTheme.accentText)
                .font(.system(size: 13, weight: .bold))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text("Selection Ready for Gemini")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DoomTheme.textPrimary)
                    Text("(\(text.count) chars)")
                        .font(.system(size: 10))
                        .foregroundStyle(DoomTheme.textSecondary)
                }

                Text(text.prefix(80).replacingOccurrences(of: "\n", with: " ") + (text.count > 80 ? "…" : ""))
                    .font(.system(size: 10))
                    .foregroundStyle(DoomTheme.textTertiary)
                    .lineLimit(1)
            }

            Spacer()

            Button(action: {
                onCopyHandoff?(text)
                controller.focusComposer()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 10))
                    Text("Copy")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(DoomTheme.primaryButtonText)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(DoomTheme.accent)
                .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copy transferred selection to clipboard")

            Button(action: {
                controller.clearHandoff()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(DoomTheme.textSecondary)
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss selection handoff")
        }
        .padding(.horizontal, DoomTheme.Spacing.m)
        .padding(.vertical, 6)
        .background(DoomTheme.surface.opacity(0.95))
        .overlay(
            Rectangle()
                .fill(DoomTheme.accent.opacity(0.3))
                .frame(height: 1),
            alignment: .bottom
        )
    }

    private var webNavigationToolbar: some View {
        HStack(spacing: DoomTheme.Spacing.xs) {
            // Back / Forward Buttons
            Button(action: { controller.goBack() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(controller.canGoBack ? DoomTheme.textPrimary : DoomTheme.textTertiary.opacity(0.3))
            }
            .buttonStyle(.plain)
            .disabled(!controller.canGoBack)
            .accessibilityLabel("Go back")

            Button(action: { controller.goForward() }) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(controller.canGoForward ? DoomTheme.textPrimary : DoomTheme.textTertiary.opacity(0.3))
            }
            .buttonStyle(.plain)
            .disabled(!controller.canGoForward)
            .accessibilityLabel("Go forward")

            Button(action: { controller.reload() }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(DoomTheme.textSecondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Reload page")

            Spacer()

            // Domain Security Badge
            HStack(spacing: 4) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(DoomTheme.accentText)

                Text("gemini.google.com")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(DoomTheme.textSecondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(DoomTheme.control)
            .clipShape(Capsule())

            Spacer()

            // External Safari Fallback
            if let onOpenInSafari = onOpenInSafari {
                Button(action: onOpenInSafari) {
                    HStack(spacing: 4) {
                        Image(systemName: "safari")
                            .font(.system(size: 11))
                        Text("Open in Safari")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(DoomTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(DoomTheme.control)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open genuine Gemini website in Safari")
            }
        }
        .padding(.horizontal, DoomTheme.Spacing.s)
        .padding(.vertical, 6)
        .background(DoomTheme.surfaceHigh)
    }

    private func errorRecoveryOverlay(message: String) -> some View {
        VStack(spacing: DoomTheme.Spacing.m) {
            Image(systemName: "network.slash")
                .font(.system(size: 32))
                .foregroundStyle(DoomTheme.warning)

            VStack(spacing: 4) {
                Text("Gemini Web Unavailable")
                    .font(.headline)
                    .foregroundStyle(DoomTheme.textPrimary)

                Text(message)
                    .font(.caption)
                    .foregroundStyle(DoomTheme.textTertiary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DoomTheme.Spacing.l)
            }

            HStack(spacing: DoomTheme.Spacing.s) {
                Button("Try Again") {
                    controller.load()
                }
                .buttonStyle(.borderedProminent)
                .tint(DoomTheme.accent)

                if let onOpenInSafari = onOpenInSafari {
                    Button("Open in Safari") {
                        onOpenInSafari()
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DoomTheme.surface.opacity(0.95))
    }
}

/// AppKit NSViewRepresentable wrapper for WKWebView
private struct WKWebViewRepresentable: NSViewRepresentable {
    let controller: GeminiWebController

    func makeNSView(context: Context) -> WKWebView {
        let view = controller.ensureWebViewCreated()
        controller.applyTheme(controller.currentTheme)
        return view
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        let targetAppearance: NSAppearance.Name = (controller.currentTheme == .dark ? .darkAqua : .aqua)
        if nsView.appearance?.name != targetAppearance {
            nsView.appearance = NSAppearance(named: targetAppearance)
            nsView.underPageBackgroundColor = (controller.currentTheme == .dark ? NSColor(srgbRed: 0x13/255.0, green: 0x13/255.0, blue: 0x14/255.0, alpha: 1.0) : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0))
        }
    }
}
#endif
