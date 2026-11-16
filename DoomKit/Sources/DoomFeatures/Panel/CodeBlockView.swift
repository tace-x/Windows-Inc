import SwiftUI
import DoomCore

public struct CodeBlockView: View {
    public let language: String?
    public let code: String
    public let isClosed: Bool
    public let currentTheme: AppTheme
    public let onCopy: (String) -> Void

    @State private var isCopied: Bool = false

    public init(
        language: String?,
        code: String,
        isClosed: Bool = true,
        currentTheme: AppTheme = .dark,
        onCopy: @escaping (String) -> Void
    ) {
        self.language = language
        self.code = code
        self.isClosed = isClosed
        self.currentTheme = currentTheme
        self.onCopy = onCopy
    }

    private var highlightedCode: AttributedString {
        SyntaxHighlightingEngine.highlight(code: code, language: language)
    }

    private var displayLanguage: String {
        if let lang = language, !lang.isEmpty {
            return lang.lowercased()
        }
        return "code"
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header Bar
            HStack {
                Text(displayLanguage)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))

                Spacer()

                Button(action: handleCopy) {
                    HStack(spacing: 4) {
                        Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 10, weight: .medium))
                        Text(isCopied ? "Copied!" : "Copy")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                    }
                    .foregroundStyle(isCopied ? DoomCarbonEmeraldTheme.emerald(for: currentTheme) : DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(DoomCarbonEmeraldTheme.elevated(for: currentTheme))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isCopied ? "Code copied" : "Copy code block")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(DoomCarbonEmeraldTheme.card(for: currentTheme))

            // Hairline separator
            Rectangle()
                .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))
                .frame(height: 1)

            // Code viewport with horizontal scrolling
            ScrollView(.horizontal, showsIndicators: true) {
                Text(highlightedCode)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .lineSpacing(3)
                    .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(DoomCarbonEmeraldTheme.secondaryBg(for: currentTheme))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(DoomCarbonEmeraldTheme.stroke(for: currentTheme), lineWidth: 1)
        )
    }

    private func handleCopy() {
        onCopy(code)
        isCopied = true
        Task {
            try? await Task.sleep(for: .milliseconds(1500))
            isCopied = false
        }
    }
}

