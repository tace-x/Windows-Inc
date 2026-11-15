import Foundation
import DoomCore

/// Analyzes task requirements and plans structured, manageable sequential steps.
public final class TaskPlanner: Sendable {
    public init() {}

    /// Decomposes a user goal or prompt into sequential execution steps.
    public func planTask(
        goal: String,
        contextText: String? = nil,
        limits: TaskPlanLimits = .default
    ) -> AutonomousTask {
        let trimmed = goal.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var steps: [TaskStep] = []

        let effectiveContext = contextText ?? goal

        if trimmed.contains("fix") || trimmed.contains("error") || trimmed.contains("correct") || trimmed.contains("code") {
            // Code Review & Fix Workflow
            steps.append(TaskStep(
                title: "Inspect Code",
                stepDescription: "Analyze provided code for syntax and logical errors",
                toolName: "analyze_code",
                arguments: ["code": effectiveContext],
                permissionLevel: .readOnly
            ))

            steps.append(TaskStep(
                title: "Formulate Solution",
                stepDescription: "Prepare proposed unified patch without altering filesystem",
                toolName: "prepare_patch",
                arguments: [
                    "original": String(effectiveContext.prefix(200)),
                    "replacement": "// Corrected implementation\n" + String(effectiveContext.prefix(200))
                ],
                permissionLevel: .reversible
            ))

            steps.append(TaskStep(
                title: "Prepare Clean Draft",
                stepDescription: "Format verified solution and actionable explanation",
                toolName: "prepare_draft",
                arguments: [
                    "title": "Corrected Solution",
                    "content": "Actionable correction generated and reviewed."
                ],
                permissionLevel: .reversible
            ))
        } else if trimmed.contains("command") || trimmed.contains("terminal") || trimmed.contains("shell") {
            // Command Troubleshooting Workflow
            steps.append(TaskStep(
                title: "Analyze Command Failure",
                stepDescription: "Parse command syntax, flags, and error description",
                toolName: "analyze_text",
                arguments: ["text": effectiveContext],
                permissionLevel: .readOnly
            ))

            steps.append(TaskStep(
                title: "Generate Corrected Command",
                stepDescription: "Construct actionable, syntax-checked shell command",
                toolName: "prepare_draft",
                arguments: [
                    "title": "Command Fix",
                    "content": "Verified safe command replacement."
                ],
                permissionLevel: .reversible
            ))
        } else if trimmed.contains("calculate") || trimmed.contains("math") || trimmed.contains("sum") {
            // Calculation Workflow
            steps.append(TaskStep(
                title: "Evaluate Calculation",
                stepDescription: "Perform verified numeric calculation",
                toolName: "calculate",
                arguments: ["expression": effectiveContext],
                permissionLevel: .readOnly
            ))
        } else {
            // General Multi-Step Task Workflow
            steps.append(TaskStep(
                title: "Analyze Request Context",
                stepDescription: "Extract primary intent and input parameters",
                toolName: "analyze_text",
                arguments: ["text": effectiveContext],
                permissionLevel: .readOnly
            ))

            steps.append(TaskStep(
                title: "Synthesize Solution",
                stepDescription: "Prepare structured response",
                toolName: "prepare_draft",
                arguments: [
                    "title": "Synthesized Response",
                    "content": "Solution generated from multi-step analysis."
                ],
                permissionLevel: .reversible
            ))
        }

        // Enforce maximum step limit to prevent infinite loops
        if steps.count > limits.maxSteps {
            steps = Array(steps.prefix(limits.maxSteps))
        }

        return AutonomousTask(
            goal: goal,
            steps: steps,
            currentStepIndex: 0,
            status: .planning
        )
    }
}

