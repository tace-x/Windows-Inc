import Testing
import Foundation
@testable import DoomCore
@testable import DoomServices

@Suite("Autonomous Coordinator & Engine Tests")
struct AutonomousCoordinatorTests {

    @Test("ToolRegistry registers default tools across all 3 levels")
    func testToolRegistry() async throws {
        let registry = ToolRegistry()
        let actions = registry.registeredTools

        #expect(actions.contains(where: { $0.name == "analyze_code" && $0.permissionLevel == .readOnly }))
        #expect(actions.contains(where: { $0.name == "analyze_text" && $0.permissionLevel == .readOnly }))
        #expect(actions.contains(where: { $0.name == "calculate" && $0.permissionLevel == .readOnly }))
        #expect(actions.contains(where: { $0.name == "prepare_patch" && $0.permissionLevel == .reversible }))
        #expect(actions.contains(where: { $0.name == "prepare_draft" && $0.permissionLevel == .reversible }))
        #expect(actions.contains(where: { $0.name == "modify_file" && $0.permissionLevel == .sensitive }))
        #expect(actions.contains(where: { $0.name == "run_command" && $0.permissionLevel == .sensitive }))

        // Execute Calculation Tool
        let calc = try #require(registry.tool(named: "calculate"))
        let calcResult = try await calc.execute(arguments: ["expression": "42"])
        #expect(calcResult.contains("42"))

        // Execute Text Analysis Tool
        let textTool = try #require(registry.tool(named: "analyze_text"))
        let textResult = try await textTool.execute(arguments: ["text": "Alpha Beta Gamma"])
        #expect(textResult.contains("3 words"))
    }

    @Test("PermissionManager enforces 3-level safety policies")
    func testPermissionManager() {
        let pm = PermissionManager()
        let limits = TaskPlanLimits.default

        let readOnlyStep = TaskStep(
            title: "Inspect Code",
            stepDescription: "Analyze AST",
            toolName: "analyze_code",
            permissionLevel: .readOnly
        )
        let decision1 = pm.evaluate(step: readOnlyStep, limits: limits)
        #expect(decision1 == .granted)

        let reversibleStep = TaskStep(
            title: "Draft Fix",
            stepDescription: "Prepare Patch",
            toolName: "prepare_patch",
            permissionLevel: .reversible
        )
        let decision2 = pm.evaluate(step: reversibleStep, limits: limits)
        #expect(decision2 == .granted)

        let sensitiveStep = TaskStep(
            title: "Apply Patch",
            stepDescription: "Write patch to file",
            toolName: "modify_file",
            arguments: ["path": "Sources/Main.swift"],
            permissionLevel: .sensitive
        )
        let decision3 = pm.evaluate(step: sensitiveStep, limits: limits)
        switch decision3 {
        case .requiresApproval(let request):
            #expect(request.toolName == "modify_file")
            #expect(request.target == "Sources/Main.swift")
        default:
            Issue.record("Expected .requiresApproval for sensitive tool")
        }

        // When approval is disabled in limits, sensitive step is granted
        let relaxedLimits = TaskPlanLimits(maxSteps: 10, timeoutSeconds: 30, requireApprovalForSensitive: false)
        let decisionRelaxed = pm.evaluate(step: sensitiveStep, limits: relaxedLimits)
        #expect(decisionRelaxed == .granted)
    }

    @Test("TaskPlanner decomposes user goals into structured plans respecting limits")
    func testTaskPlanner() {
        let planner = TaskPlanner()

        let task = planner.planTask(goal: "Fix compilation error in panel view", contextText: "let x = 1")
        #expect(task.steps.count >= 2)
        #expect(task.steps[0].toolName == "analyze_code")
        #expect(task.steps[0].permissionLevel == .readOnly)

        // Strict maxSteps limit clamping
        let restrictedLimits = TaskPlanLimits(maxSteps: 2, timeoutSeconds: 30, requireApprovalForSensitive: true)
        let clampedTask = planner.planTask(goal: "Fix error in code and prepare draft", limits: restrictedLimits)
        #expect(clampedTask.steps.count <= 2)
    }

    @Test("ExecutionCoordinator executes safe sequential steps to completion")
    func testExecutionCoordinatorCompletion() async throws {
        let coordinator = ExecutionCoordinator()

        let step1 = TaskStep(
            title: "Word Count",
            stepDescription: "Count words in sample",
            toolName: "analyze_text",
            arguments: ["text": "one two three four five"],
            permissionLevel: .readOnly
        )
        let step2 = TaskStep(
            title: "Compute Total",
            stepDescription: "Evaluate expression",
            toolName: "calculate",
            arguments: ["expression": "5 * 10"],
            permissionLevel: .readOnly
        )

        var task = AutonomousTask(
            goal: "Process text and calculate totals",
            steps: [step1, step2]
        )

        let result = try await coordinator.execute(task: &task)
        #expect(result.status == .completed)
        #expect(result.steps.allSatisfy { $0.status == .completed })
        #expect(result.finalSummary != nil)
    }

    @Test("ExecutionCoordinator halts and requests approval when reaching sensitive steps")
    func testExecutionCoordinatorHaltsForApproval() async throws {
        let coordinator = ExecutionCoordinator()

        let step1 = TaskStep(
            title: "Inspect Target",
            stepDescription: "Analyze file",
            toolName: "analyze_text",
            arguments: ["text": "Target configuration"],
            permissionLevel: .readOnly
        )
        let step2 = TaskStep(
            title: "Update Config File",
            stepDescription: "Overwrite configuration",
            toolName: "modify_file",
            arguments: ["path": "Config/Target.xcconfig"],
            permissionLevel: .sensitive
        )

        var task = AutonomousTask(
            goal: "Inspect and update config",
            steps: [step1, step2]
        )

        do {
            _ = try await coordinator.execute(task: &task)
            Issue.record("Expected awaitingApproval error to be thrown")
        } catch let AutonomousExecutionError.awaitingApproval(request) {
            #expect(request.toolName == "modify_file")
            #expect(task.status == .awaitingApproval)
            #expect(task.pendingApproval != nil)
            #expect(task.currentStepIndex == 1)
        }
    }
}
