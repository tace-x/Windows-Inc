#if canImport(WebKit) && canImport(AppKit)
import WebKit
import AppKit
import SwiftUI
import DoomCore

/// Unified container view presenting an isolated genuine Web AI workspace inside the DOOM floating panel.
@MainActor
public struct WebAIContainerView: View {
    @Bindable public var provider: BaseWebAIProvider
    public var currentTheme: AppTheme
    public var opacity: Double
    public var onOpacityChanged: ((Double) -> Void)?
    public var onOpenInBrowser: ((URL) -> Void)?
    public var onCopyHandoff: ((String) -> Void)?

    public init(
        provider: BaseWebAIProvider,
        currentTheme: AppTheme = .dark,
        opacity: Double = 1.0,
        onOpacityChanged: ((Double) -> Void)? = nil,
        onOpenInBrowser: ((URL) -> Void)? = nil,
        onCopyHandoff: ((String) -> Void)? = nil
    ) {
        self.provider = provider
        self.currentTheme = currentTheme
        self.opacity = opacity
        self.onOpacityChanged = onOpacityChanged
        self.onOpenInBrowser = onOpenInBrowser
        self.onCopyHandoff = onCopyHandoff
    }

    public var body: some View {
        VStack(spacing: 0) {
            WebAINavigationBar(
                provider: provider,
                currentTheme: currentTheme,
                opacity: opacity,
                onOpacityChanged: onOpacityChanged,
                onOpenInBrowser: onOpenInBrowser
            )

            if provider.isLoading {
                ProgressView(value: max(0.08, provider.estimatedProgress), total: 1.0)
                    .progressViewStyle(.linear)
                    .tint(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                    .frame(height: 2)
            }

            if let handoffText = provider.pendingHandoffText {
                handoffBanner(text: handoffText)
            }

            if let issue = provider.compatibilityIssueMessage, provider.lastErrorMessage == nil {
                compatibilityBanner(message: issue)
            }

            ZStack {
                WebAIHostRepresentable(provider: provider, theme: currentTheme)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let error = provider.lastErrorMessage {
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
                    Text("Selection Ready for \(provider.descriptor.displayName)")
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
                provider.focusComposer()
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
                provider.clearHandoff()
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

    private func compatibilityBanner(message: String) -> some View {
        HStack(spacing: DoomTheme.Spacing.s) {
            Image(systemName: "exclamationmark.shield")
                .foregroundStyle(DoomCarbonEmeraldTheme.warning)
                .font(.system(size: 12, weight: .semibold))

            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                .lineLimit(2)

            Spacer()

            Button("Open in Browser") {
                onOpenInBrowser?(provider.currentURL)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: currentTheme))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
            .clipShape(RoundedRectangle(cornerRadius: 5))

            Button(action: {
                provider.compatibilityIssueMessage = nil
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss compatibility notice")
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

    private func errorRecoveryOverlay(message: String) -> some View {
        VStack(spacing: DoomTheme.Spacing.m) {
            Image(systemName: "network.slash")
                .font(.system(size: 32))
                .foregroundStyle(DoomCarbonEmeraldTheme.warning)

            VStack(spacing: 4) {
                Text("\(provider.descriptor.displayName) Web Unavailable")
                    .font(.headline)
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))

                Text(message)
                    .font(.caption)
                    .foregroundStyle(DoomCarbonEmeraldTheme.textMuted(for: currentTheme))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DoomTheme.Spacing.l)

                Text(provider.descriptor.compatibilityNote)
                    .font(.caption2)
                    .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DoomTheme.Spacing.l)
                    .padding(.top, 2)
            }

            HStack(spacing: DoomTheme.Spacing.s) {
                Button("Try Again") {
                    provider.loadHome()
                }
                .buttonStyle(.plain)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: currentTheme))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                .clipShape(RoundedRectangle(cornerRadius: 6))

                Button("Open in Browser") {
                    onOpenInBrowser?(provider.currentURL)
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DoomCarbonEmeraldTheme.bg(for: currentTheme).opacity(0.95))
    }
}

/// AppKit NSView container hosting lazily instantiated WKWebView siblings.
/// Switching between web modes toggles `.isHidden` without destroying or reloading WebViews.
@MainActor
public final class WebAIHostContainerView: NSView {
    private var mountedWebViews: [WebAIProviderID: WKWebView] = [:]

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    public func activate(providerID: WebAIProviderID, webView: WKWebView) {
        if mountedWebViews[providerID] !== webView {
            mountedWebViews[providerID]?.removeFromSuperview()
            mountedWebViews[providerID] = webView
        }

        if webView.superview !== self {
            webView.removeFromSuperview()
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

        for (id, hosted) in mountedWebViews {
            hosted.isHidden = (id != providerID)
        }
    }

    public override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }
}

private struct WebAIHostRepresentable: NSViewRepresentable {
    let provider: BaseWebAIProvider
    let theme: AppTheme

    func makeNSView(context: Context) -> WebAIHostContainerView {
        let container = WebAIHostContainerView(frame: .zero)
        let view = provider.ensureWebViewCreated()
        provider.applyTheme(theme)
        container.activate(providerID: provider.providerID, webView: view)
        return container
    }

    func updateNSView(_ container: WebAIHostContainerView, context: Context) {
        let view = provider.ensureWebViewCreated()
        provider.applyTheme(theme)
        container.activate(providerID: provider.providerID, webView: view)
    }
}
#endif
