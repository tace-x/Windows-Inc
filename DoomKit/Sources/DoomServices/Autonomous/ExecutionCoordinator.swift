import Foundation
import DoomCore
import OSLog

private let logger = Logger(subsystem: BrandIdentity.logSubsystem, category: "autonomous-coordinator")

public enum AutonomousExecutionError: Error, Equatable, Sendable {
    case cancelled
    case timedOut
    case toolNotFound(String)
    case maxStepsExceeded
    case awaitingApproval(ApprovalRequest)
    case stepFailed(String)
}

/// Orchestrates sequential execution of autonomous task steps with strict safety limits.
public final class ExecutionCoordinator: Sendable {
    public let toolRegistry: ToolRegistry
    public let permissionManager: PermissionManager

    public init(
        toolRegistry: ToolRegistry = ToolRegistry(),
        permissionManager: PermissionManager = PermissionManager()
    ) {
        self.toolRegistry = toolRegistry
        self.permissionManager = permissionManager
    }

    /// Executes the steps of an autonomous task sequentially up to the configured limits.
    public func execute(
        task: inout AutonomousTask,
        limits: TaskPlanLimits = .default,
        onProgress: (@Sendable (AutonomousTask) -> Void)? = nil
    ) async throws -> AutonomousTask {
        if Task.isCancelled {
            task.status = .cancelled
            throw AutonomousExecutionError.cancelled
        }

        task.status = .executing
        onProgress?(task)

        let startTime = Date()

        while task.currentStepIndex < task.steps.count {
            if Task.isCancelled {
                task.status = .cancelled
                onProgress?(task)
                throw AutonomousExecutionError.cancelled
            }

            // Check execution timeout
            let elapsed = Date().timeIntervalSince(startTime)
            if elapsed > limits.timeoutSeconds {
                task.status = .failed
                task.finalSummary = "Autonomous task timed out after \(String(format: "%.1f", elapsed))s"
                onProgress?(task)
                throw AutonomousExecutionError.timedOut
            }

            // Enforce max step limit
            if task.currentStepIndex >= limits.maxSteps {
                task.status = .failed
                task.finalSummary = "Task halted: exceeded maximum step limit of \(limits.maxSteps)"
                onProgress?(task)
                throw AutonomousExecutionError.maxStepsExceeded
            }

            var currentStep = task.steps[task.currentStepIndex]
            currentStep.status = .running
            task.steps[task.currentStepIndex] = currentStep
            onProgress?(task)

            // Evaluate permissions
            let decision = permissionManager.evaluate(step: currentStep, limits: limits)
            switch decision {
            case .requiresApproval(let request):
                currentStep.status = .awaitingApproval
                task.steps[task.currentStepIndex] = currentStep
                task.status = .awaitingApproval
                task.pendingApproval = request
                onProgress?(task)
                throw AutonomousExecutionError.awaitingApproval(request)

            case .denied(let reason):
                currentStep.status = .failed
                currentStep.errorMessage = "Permission denied: \(reason)"
                task.steps[task.currentStepIndex] = currentStep
                task.status = .failed
                onProgress?(task)
                throw AutonomousExecutionError.stepFailed("Permission denied: \(reason)")

            case .granted:
                break
            }

            // Execute the tool
            guard let tool = toolRegistry.tool(named: currentStep.toolName) else {
                currentStep.status = .failed
                currentStep.errorMessage = "Tool [\(currentStep.toolName)] not found in registry"
                task.steps[task.currentStepIndex] = currentStep
                task.status = .failed
                onProgress?(task)
                throw AutonomousExecutionError.toolNotFound(currentStep.toolName)
            }

            do {
                logger.notice("Executing step [\(currentStep.title, privacy: .public)] using [\(currentStep.toolName, privacy: .public)]...")
                let output = try await tool.execute(arguments: currentStep.arguments)
                currentStep.status = .completed
                currentStep.result = output
                task.steps[task.currentStepIndex] = currentStep
                task.currentStepIndex += 1
                onProgress?(task)
            } catch {
                currentStep.status = .failed
                currentStep.errorMessage = error.localizedDescription
                task.steps[task.currentStepIndex] = currentStep
                task.status = .failed
                onProgress?(task)
                throw AutonomousExecutionError.stepFailed(error.localizedDescription)
            }
        }

        task.status = .completed
        let completedSteps = task.steps.filter { $0.status == .completed }.count
        task.finalSummary = "Autonomous execution complete: \(completedSteps) step\(completedSteps == 1 ? "" : "s") successfully executed."
        onProgress?(task)

        return task
    }

    /// Resumes execution after the user explicitly approves a sensitive action.
    public func approveAndResume(
        task: inout AutonomousTask,
        limits: TaskPlanLimits = .default,
        onProgress: (@Sendable (AutonomousTask) -> Void)? = nil
    ) async throws -> AutonomousTask {
        guard task.status == .awaitingApproval, task.pendingApproval != nil else {
            return task
        }

        task.pendingApproval = nil
        var currentStep = task.steps[task.currentStepIndex]

        // User approved: execute the tool
        guard let tool = toolRegistry.tool(named: currentStep.toolName) else {
            throw AutonomousExecutionError.toolNotFound(currentStep.toolName)
        }

        let output = try await tool.execute(arguments: currentStep.arguments)
        currentStep.status = .completed
        currentStep.result = output
        task.steps[task.currentStepIndex] = currentStep
        task.currentStepIndex += 1

        // Continue with remaining steps if any
        return try await execute(task: &task, limits: limits, onProgress: onProgress)
    }

    /// Cancels execution when the user rejects a sensitive action.
    public func reject(
        task: inout AutonomousTask,
        onProgress: (@Sendable (AutonomousTask) -> Void)? = nil
    ) {
        task.pendingApproval = nil
        if task.currentStepIndex < task.steps.count {
            task.steps[task.currentStepIndex].status = .skipped
        }
        task.status = .cancelled
        task.finalSummary = "Action was declined by the user. Execution halted."
        onProgress?(task)
    }
}

