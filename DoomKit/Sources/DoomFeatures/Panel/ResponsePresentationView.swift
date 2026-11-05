import SwiftUI

public struct ResponsePresentationView: View {
    public let text: String
    public let onCopyCode: ((String) -> Void)?

    public init(text: String, onCopyCode: ((String) -> Void)? = nil) {
        self.text = text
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
                    attributed[range].underlineStyle = Text.LineStyle(pattern: .solid, color: DoomTheme.accentText)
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
            case .codeBlock(_, _, let code, _):
                var codeAttr = AttributedString(code)
                codeAttr.font = .system(size: 12, weight: .regular, design: .monospaced)
                result.append(codeAttr)
            case .heading(_, let text):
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
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            ForEach(blocks) { block in
                switch block {
                case .codeBlock(_, let language, let code, let isClosed):
                    CodeBlockView(
                        language: language,
                        code: code,
                        isClosed: isClosed,
                        onCopy: { copiedCode in
                            onCopyCode?(copiedCode)
                        }
                    )
                case .heading(let level, let text):
                    headingView(level: level, text: text)
                case .paragraph(let text):
                    Text(Self.formatProse(text))
                        .font(.system(.body))
                        .lineSpacing(2)
                        .foregroundStyle(DoomTheme.textPrimary)
                        .textSelection(.enabled)
                case .unorderedList(let items):
                    unorderedListView(items: items)
                case .orderedList(let items):
                    orderedListView(items: items)
                case .blockQuote(let text):
                    blockQuoteView(text: text)
                case .thematicBreak:
                    Rectangle()
                        .fill(DoomTheme.steel.opacity(0.4))
                        .frame(height: 1)
                        .padding(.vertical, 4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func headingView(level: Int, text: String) -> some View {
        let font: Font = switch level {
        case 1: .title2.weight(.bold)
        case 2: .title3.weight(.bold)
        case 3: .headline.weight(.semibold)
        default: .subheadline.weight(.semibold)
        }

        Text(Self.formatProse(text))
            .font(font)
            .foregroundStyle(DoomTheme.textPrimary)
            .textSelection(.enabled)
            .padding(.top, level <= 2 ? 4 : 2)
    }

    @ViewBuilder
    private func unorderedListView(items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 8) {
                    Text("•")
                        .font(.system(.body, weight: .bold))
                        .foregroundStyle(DoomTheme.accentText)
                    Text(Self.formatProse(item))
                        .font(.system(.body))
                        .foregroundStyle(DoomTheme.textPrimary)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(.leading, 4)
    }

    @ViewBuilder
    private func orderedListView(items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                HStack(alignment: .top, spacing: 8) {
                    Text("\(idx + 1).")
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(DoomTheme.textSecondary)
                    Text(Self.formatProse(item))
                        .font(.system(.body))
                        .foregroundStyle(DoomTheme.textPrimary)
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
                .fill(DoomTheme.steel)
                .frame(width: 3)

            Text(Self.formatProse(text))
                .font(.system(.body).italic())
                .foregroundStyle(DoomTheme.textSecondary)
                .textSelection(.enabled)
        }
        .padding(.vertical, 2)
    }
}
