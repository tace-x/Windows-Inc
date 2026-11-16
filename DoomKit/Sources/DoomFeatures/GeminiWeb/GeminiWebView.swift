#if canImport(WebKit) && canImport(AppKit)
import WebKit
import AppKit
import SwiftUI
import DoomCore

/// SwiftUI view hosting the genuine Google Gemini Web interface.
@MainActor
public struct GeminiWebView: View {
    @Bindable public var controller: GeminiWebController
    public var currentTheme: AppTheme
    public var opacity: Double
    public var onOpacityChanged: ((Double) -> Void)?
    public var onOpenInSafari: (() -> Void)?
    public var onCopyHandoff: ((String) -> Void)?

    public init(
        controller: GeminiWebController,
        currentTheme: AppTheme = .dark,
        opacity: Double = 1.0,
        onOpacityChanged: ((Double) -> Void)? = nil,
        onOpenInSafari: (() -> Void)? = nil,
        onCopyHandoff: ((String) -> Void)? = nil
    ) {
        self.controller = controller
        self.currentTheme = currentTheme
        self.opacity = opacity
        self.onOpacityChanged = onOpacityChanged
        self.onOpenInSafari = onOpenInSafari
        self.onCopyHandoff = onCopyHandoff
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Opacity-Control Toolbar (replacing old browser navigation stripe)
            opacityControlToolbar

            // Loading Progress Bar
            if controller.isLoading {
                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                    .frame(height: 2)
            }

            // Handoff Banner (if selection text was transferred)
            if let handoffText = controller.pendingHandoffText {
                handoffBanner(text: handoffText)
            }

            // Web Content or Error State
            ZStack {
                WKWebViewRepresentable(controller: controller, theme: currentTheme)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let error = controller.lastErrorMessage {
                    errorRecoveryOverlay(message: error)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DoomCarbonEmeraldTheme.bg(for: currentTheme))
    }

    private func handoffBanner(text: String) -> some View {
        HStack(spacing: DoomTheme.Spacing.s) {
            Image(systemName: "sparkles")
                .foregroundStyle(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                .font(.system(size: 13, weight: .bold))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text("Selection Ready for Gemini")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                    Text("(\(text.count) chars)")
                        .font(.system(size: 10))
                        .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                }

                Text(text.prefix(80).replacingOccurrences(of: "\n", with: " ") + (text.count > 80 ? "…" : ""))
                    .font(.system(size: 10))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textMuted(for: currentTheme))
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
                .foregroundStyle(DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: currentTheme))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copy transferred selection to clipboard")

            Button(action: {
                controller.clearHandoff()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss selection handoff")
        }
        .padding(.horizontal, DoomTheme.Spacing.m)
        .padding(.vertical, 6)
        .background(DoomCarbonEmeraldTheme.card(for: currentTheme))
        .overlay(
            Rectangle()
                .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))
                .frame(height: 1),
            alignment: .bottom
        )
    }

    private var opacityControlToolbar: some View {
        HStack(spacing: DoomTheme.Spacing.s) {
            // Transparency Icon Button (click to restore full 100% opacity)
            Button(action: {
                onOpacityChanged?(1.0)
            }) {
                Image(systemName: opacity <= 0.001 ? "circle.dashed" : (opacity < 1.0 ? "circle.lefthalf.filled" : "circle.fill"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Restore 100% opacity")
            .accessibilityLabel("Restore 100% opacity")

            // Minimal Horizontal Slider
            Slider(
                value: Binding(
                    get: { opacity },
                    set: { onOpacityChanged?($0) }
                ),
                in: 0.00...1.00
            )
            .controlSize(.small)
            .tint(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
            .accessibilityLabel("Window Opacity")

            // Percentage Indicator (click to restore full 100% opacity)
            Button(action: {
                onOpacityChanged?(1.0)
            }) {
                Text("\(Int(round(opacity * 100)))%")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                    .frame(width: 38, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Click to restore 100% opacity")
            .accessibilityLabel("Current opacity: \(Int(round(opacity * 100))) percent")
        }
        .padding(.horizontal, DoomTheme.Spacing.m)
        .padding(.vertical, 5)
        .background(DoomCarbonEmeraldTheme.bg(for: currentTheme))
        .overlay(
            Rectangle()
                .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))
                .frame(height: 1),
            alignment: .bottom
        )
    }

    private func errorRecoveryOverlay(message: String) -> some View {
        VStack(spacing: DoomTheme.Spacing.m) {
            Image(systemName: "network.slash")
                .font(.system(size: 32))
                .foregroundStyle(DoomCarbonEmeraldTheme.warning)

            VStack(spacing: 4) {
                Text("Gemini Web Unavailable")
                    .font(.headline)
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))

                Text(message)
                    .font(.caption)
                    .foregroundStyle(DoomCarbonEmeraldTheme.textMuted(for: currentTheme))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DoomTheme.Spacing.l)
            }

            HStack(spacing: DoomTheme.Spacing.s) {
                Button("Try Again") {
                    controller.load()
                }
                .buttonStyle(.plain)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: currentTheme))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                .clipShape(RoundedRectangle(cornerRadius: 6))

                if let onOpenInSafari = onOpenInSafari {
                    Button("Open in Safari") {
                        onOpenInSafari()
                    }
                    .buttonStyle(.plain)
                    .font(.system(.subheadline, weight: .medium))
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(DoomCarbonEmeraldTheme.elevated(for: currentTheme))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DoomCarbonEmeraldTheme.bg(for: currentTheme).opacity(0.95))
    }
}

/// Dedicated native AppKit container for WKWebView enforcing strict Auto Layout pinning
/// and preventing intrinsic content size feedback loops with SwiftUI.
@MainActor
public final class WKWebViewHostContainerView: NSView {
    private weak var hostedWebView: WKWebView?

    public init(webView: WKWebView) {
        self.hostedWebView = webView
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        if webView.superview != nil {
            webView.removeFromSuperview()
        }

        webView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(webView)

        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        webView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        webView.setContentHuggingPriority(.defaultLow, for: .vertical)
        webView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        webView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    public override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }
}

/// AppKit NSViewRepresentable wrapper for WKWebView
private struct WKWebViewRepresentable: NSViewRepresentable {
    let controller: GeminiWebController
    let theme: AppTheme

    func makeNSView(context: Context) -> WKWebViewHostContainerView {
        let view = controller.ensureWebViewCreated()
        controller.applyTheme(theme)
        return WKWebViewHostContainerView(webView: view)
    }

    func updateNSView(_ container: WKWebViewHostContainerView, context: Context) {
        guard let nsView = controller.webView else { return }
        if nsView.superview != container {
            if nsView.superview != nil {
                nsView.removeFromSuperview()
            }
            nsView.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(nsView)
            NSLayoutConstraint.activate([
                nsView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                nsView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                nsView.topAnchor.constraint(equalTo: container.topAnchor),
                nsView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
            ])
        }

        let targetAppearance: NSAppearance.Name = (theme == .dark ? .darkAqua : .aqua)
        if nsView.appearance?.name != targetAppearance {
            nsView.appearance = NSAppearance(named: targetAppearance)
            nsView.underPageBackgroundColor = (theme == .dark
                ? NSColor(srgbRed: 0x13/255.0, green: 0x13/255.0, blue: 0x14/255.0, alpha: 1.0)
                : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0))
        }
    }
}
#endif
