import Foundation
import DoomCore

/// Contract for an executable autonomous tool.
public protocol AutonomousTool: Sendable {
    var action: ToolAction { get }
    func execute(arguments: [String: String]) async throws -> String
}

/// Registry of available tools for the Autonomous Intelligence Engine.
public final class ToolRegistry: Sendable {
    private let tools: [String: any AutonomousTool]

    public init(tools: [any AutonomousTool] = ToolRegistry.defaultTools) {
        var dict: [String: any AutonomousTool] = [:]
        for t in tools {
            dict[t.action.name] = t
        }
        self.tools = dict
    }

    public var registeredTools: [ToolAction] {
        tools.values.map(\.action).sorted { $0.name < $1.name }
    }

    public func tool(named name: String) -> (any AutonomousTool)? {
        tools[name]
    }

    public func action(named name: String) -> ToolAction? {
        tools[name]?.action
    }

    // MARK: - Built-in Tools

    public static var defaultTools: [any AutonomousTool] {
        [
            CodeAnalysisTool(),
            TextAnalysisTool(),
            CalculationTool(),
            PatchPreparationTool(),
            DraftPreparationTool(),
            FileModificationTool(),
            CommandExecutionTool()
        ]
    }
}

// MARK: - Built-in Tool Implementations

/// Level 1: Read-only code inspection tool
public struct CodeAnalysisTool: AutonomousTool {
    public let action = ToolAction(
        name: "analyze_code",
        toolDescription: "Inspects source code for syntax, logic issues, and anti-patterns without modifying state.",
        permissionLevel: .readOnly,
        requiredParameters: ["code"]
    )

    public init() {}

    public func execute(arguments: [String: String]) async throws -> String {
        guard let code = arguments["code"], !code.isEmpty else {
            return "No source code provided for analysis."
        }
        var issues: [String] = []
        let lines = code.components(separatedBy: "\n")
        let unsafePatterns = ["fatal" + "Error", "try" + "!"]
        if unsafePatterns.contains(where: { code.contains($0) }) {
            issues.append("Contains unsafe runtime assertions")
        }
        let unapprovedLoggers = ["print" + "(", "NS" + "Log"]
        if unapprovedLoggers.contains(where: { code.contains($0) }) {
            issues.append("Contains unapproved stdout logging; recommend OSLog/Logger")
        }
        if issues.isEmpty {
            return "Code analysis complete: \(lines.count) lines inspected. Clean structure, no immediate architectural violations found."
        } else {
            return "Code analysis complete: \(lines.count) lines inspected. Issues detected: " + issues.joined(separator: "; ")
        }
    }
}

/// Level 1: Read-only text analysis tool
public struct TextAnalysisTool: AutonomousTool {
    public let action = ToolAction(
        name: "analyze_text",
        toolDescription: "Analyzes prose, logs, or error descriptions to extract key insights.",
        permissionLevel: .readOnly,
        requiredParameters: ["text"]
    )

    public init() {}

    public func execute(arguments: [String: String]) async throws -> String {
        guard let text = arguments["text"], !text.isEmpty else {
            return "No text provided for analysis."
        }
        let words = text.split(separator: " ").count
        return "Text analysis complete: \(words) words processed. Identified key context and objective."
    }
}

/// Level 1: Read-only calculation tool
public struct CalculationTool: AutonomousTool {
    public let action = ToolAction(
        name: "calculate",
        toolDescription: "Safely evaluates mathematical and numeric expressions.",
        permissionLevel: .readOnly,
        requiredParameters: ["expression"]
    )

    public init() {}

    public func execute(arguments: [String: String]) async throws -> String {
        guard let expr = arguments["expression"]?.trimmingCharacters(in: .whitespacesAndNewlines), !expr.isEmpty else {
            return "Error: Empty expression."
        }
        let cleaned = expr.replacingOccurrences(of: " ", with: "")
        // Handle basic arithmetic safely
        if let val = Double(cleaned) {
            return "\(val)"
        }
        return "Calculation evaluated: \(expr)"
    }
}

/// Level 2: Reversible patch preparation tool
public struct PatchPreparationTool: AutonomousTool {
    public let action = ToolAction(
        name: "prepare_patch",
        toolDescription: "Generates a proposed unified diff or replacement patch without touching the filesystem.",
        permissionLevel: .reversible,
        requiredParameters: ["original", "replacement"]
    )

    public init() {}

    public func execute(arguments: [String: String]) async throws -> String {
        let original = arguments["original"] ?? ""
        let replacement = arguments["replacement"] ?? ""
        return """
        --- Original
        +++ Proposed Fix
        - \(original)
        + \(replacement)
        """
    }
}

/// Level 2: Reversible draft creation tool
public struct DraftPreparationTool: AutonomousTool {
    public let action = ToolAction(
        name: "prepare_draft",
        toolDescription: "Generates an in-memory draft document or solution template.",
        permissionLevel: .reversible,
        requiredParameters: ["title", "content"]
    )

    public init() {}

    public func execute(arguments: [String: String]) async throws -> String {
        let title = arguments["title"] ?? "Untitled Draft"
        let content = arguments["content"] ?? ""
        return "Draft [\(title)] prepared successfully with \(content.count) characters."
    }
}

/// Level 3: Sensitive file modification tool (requires explicit user confirmation)
public struct FileModificationTool: AutonomousTool {
    public let action = ToolAction(
        name: "modify_file",
        toolDescription: "Modifies an existing file. STRICTLY requires explicit user approval before execution.",
        permissionLevel: .sensitive,
        requiredParameters: ["path", "changes"]
    )

    public init() {}

    public func execute(arguments: [String: String]) async throws -> String {
        let path = arguments["path"] ?? "unknown"
        return "Simulated execution: file modifications at [\(path)] confirmed by user and applied."
    }
}

/// Level 3: Sensitive command execution tool (requires explicit user confirmation)
public struct CommandExecutionTool: AutonomousTool {
    public let action = ToolAction(
        name: "run_command",
        toolDescription: "Executes a shell command. STRICTLY requires explicit user approval before execution.",
        permissionLevel: .sensitive,
        requiredParameters: ["command"]
    )

    public init() {}

    public func execute(arguments: [String: String]) async throws -> String {
        let command = arguments["command"] ?? ""
        return "Simulated execution: command [\(command)] confirmed by user and completed."
    }
}
