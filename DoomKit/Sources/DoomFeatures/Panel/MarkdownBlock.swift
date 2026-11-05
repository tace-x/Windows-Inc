import Foundation

public enum MarkdownBlock: Equatable, Sendable, Identifiable {
    case heading(level: Int, text: String)
    case paragraph(text: String)
    case codeBlock(id: String, language: String?, code: String, isClosed: Bool)
    case unorderedList(items: [String])
    case orderedList(items: [String])
    case blockQuote(text: String)
    case thematicBreak

    public var id: String {
        switch self {
        case .heading(let level, let text):
            return "heading-\(level)-\(text.hashValue)"
        case .paragraph(let text):
            return "para-\(text.hashValue)"
        case .codeBlock(let id, _, _, _):
            return id
        case .unorderedList(let items):
            return "ul-\(items.joined().hashValue)"
        case .orderedList(let items):
            return "ol-\(items.joined().hashValue)"
        case .blockQuote(let text):
            return "quote-\(text.hashValue)"
        case .thematicBreak:
            return "hr"
        }
    }
}

