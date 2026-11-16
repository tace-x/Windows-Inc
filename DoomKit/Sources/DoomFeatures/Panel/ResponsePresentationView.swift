import SwiftUI
import DoomCore

public struct ResponsePresentationView: View {
    public let text: String
    public let currentTheme: AppTheme
    public let onCopyCode: ((String) -> Void)?

    public init(text: String, currentTheme: AppTheme = .dark, onCopyCode: ((String) -> Void)? = nil) {
        self.text = text
        self.currentTheme = currentTheme
        self.onCopyCode = onCopyCode
    }

    public var blocks: [MarkdownBlock] {
        MarkdownDocumentParser.parse(text)
    }

    public var attributedContent: AttributedString {
        Self.formatMarkdown(text)
    }

    public static func formatProse(_ raw: String) -> AttributedString {
        do {
            var options = AttributedString.MarkdownParsingOptions()
            options.interpretedSyntax = .inlineOnlyPreservingWhitespace
            var attributed = try AttributedString(markdown: raw, options: options)

            // Remove interactive links and replace with accentText underline per UI_SPECIFICATION.md §3.6
            for run in attributed.runs {
                if run.link != nil {
                    let range = run.range
                    attributed[range].link = nil
                    attributed[range].underlineStyle = Text.LineStyle(pattern: .solid, color: DoomCarbonEmeraldTheme.primaryEmerald)
                }
            }
            return attributed
        } catch {
            return AttributedString(raw)
        }
    }

    public static func formatMarkdown(_ raw: String) -> AttributedString {
        let parsedBlocks = MarkdownDocumentParser.parse(raw)
        guard !parsedBlocks.isEmpty else {
            return formatProse(raw)
        }

        var result = AttributedString()

        for (index, block) in parsedBlocks.enumerated() {
            if index > 0 {
                result.append(AttributedString("\n\n"))
            }
            switch block {
            case let .codeBlock(_, _, code, _):
                var codeAttr = AttributedString(code)
                codeAttr.font = .system(size: 12, weight: .regular, design: .monospaced)
                result.append(codeAttr)
            case let .heading(_, text):
                var headingAttr = formatProse(text)
                headingAttr.inlinePresentationIntent = .stronglyEmphasized
                result.append(headingAttr)
            case .paragraph(let text):
                result.append(formatProse(text))
            case .blockQuote(let text):
                result.append(formatProse(text))
            case .unorderedList(let items):
                for (itemIdx, item) in items.enumerated() {
                    if itemIdx > 0 { result.append(AttributedString("\n")) }
                    result.append(AttributedString("• "))
                    result.append(formatProse(item))
                }
            case .orderedList(let items):
                for (itemIdx, item) in items.enumerated() {
                    if itemIdx > 0 { result.append(AttributedString("\n")) }
                    result.append(AttributedString("\(itemIdx + 1). "))
                    result.append(formatProse(item))
                }
            case .thematicBreak:
                result.append(AttributedString("---"))
            }
        }
        return result
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(blocks) { block in
                switch block {
                case let .codeBlock(_, language, code, isClosed):
                    CodeBlockView(
                        language: language,
                        code: code,
                        isClosed: isClosed,
                        currentTheme: currentTheme,
                        onCopy: { copiedCode in
                            onCopyCode?(copiedCode)
                        }
                    )
                case .heading(let level, let text):
                    headingView(level: level, text: text)
                case .paragraph(let text):
                    Text(Self.formatProse(text))
                        .font(.system(size: 13, weight: .regular))
                        .lineSpacing(3)
                        .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                        .textSelection(.enabled)
                case .unorderedList(let items):
                    unorderedListView(items: items)
                case .orderedList(let items):
                    orderedListView(items: items)
                case .blockQuote(let text):
                    blockQuoteView(text: text)
                case .thematicBreak:
                    Rectangle()
                        .fill(DoomCarbonEmeraldTheme.stroke(for: currentTheme))
                        .frame(height: 1)
                        .padding(.vertical, 4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func headingView(level: Int, text: String) -> some View {
        let (font, color): (Font, Color) = switch level {
        case 1:
            (.system(size: 16, weight: .bold), DoomCarbonEmeraldTheme.text(for: currentTheme))
        case 2:
            (.system(size: 14.5, weight: .semibold), DoomCarbonEmeraldTheme.text(for: currentTheme))
        case 3:
            (.system(size: 13, weight: .semibold), DoomCarbonEmeraldTheme.text(for: currentTheme))
        default:
            (.system(size: 12.5, weight: .semibold), DoomCarbonEmeraldTheme.textSec(for: currentTheme))
        }

        Text(Self.formatProse(text))
            .font(font)
            .foregroundStyle(color)
            .textSelection(.enabled)
            .padding(.top, level <= 2 ? 4 : 2)
    }

    @ViewBuilder
    private func unorderedListView(items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 8) {
                    Text("•")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.emerald(for: currentTheme))
                    Text(Self.formatProse(item))
                        .font(.system(size: 13, weight: .regular))
                        .lineSpacing(2)
                        .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                        .textSelection(.enabled)
                }
            }
        }
        .padding(.leading, 4)
    }

    @ViewBuilder
    private func orderedListView(items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                HStack(alignment: .top, spacing: 8) {
                    Text("\(idx + 1).")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                    Text(Self.formatProse(item))
                        .font(.system(size: 13, weight: .regular))
                        .lineSpacing(2)
                        .foregroundStyle(DoomCarbonEmeraldTheme.text(for: currentTheme))
                        .textSelection(.enabled)
                }
            }
        }
        .padding(.leading, 4)
    }

    @ViewBuilder
    private func blockQuoteView(text: String) -> some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(DoomCarbonEmeraldTheme.emerald(for: currentTheme).opacity(0.8))
                .frame(width: 3)

            Text(Self.formatProse(text))
                .font(.system(size: 13, weight: .regular).italic())
                .foregroundStyle(DoomCarbonEmeraldTheme.textSec(for: currentTheme))
                .textSelection(.enabled)
        }
        .padding(.vertical, 2)
    }
}
