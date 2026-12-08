import Testing
import Foundation
@testable import DoomCore

@Suite("Autonomous Task & Domain Models Tests")
struct AutonomousTaskTests {

    @Test("PanelMode enum cases and display names")
    func testPanelMode() {
        #expect(PanelMode.allCases == [.doom, .gemini, .chatgpt, .claude, .deepseek, .auto])
        #expect(PanelMode.allCases.count == 6)
        #expect(PanelMode.doom.rawValue == "DOOM")
        #expect(PanelMode.gemini.rawValue == "GEMINI")
        #expect(PanelMode.chatgpt.rawValue == "CHATGPT")
        #expect(PanelMode.claude.rawValue == "CLAUDE")
        #expect(PanelMode.deepseek.rawValue == "DEEPSEEK")
        #expect(PanelMode.auto.rawValue == "AUTO")
        #expect(PanelMode.doom.displayName == "DOOM")
        #expect(PanelMode.gemini.displayName == "GEMINI")
        #expect(PanelMode.chatgpt.displayName == "CHATGPT")
        #expect(PanelMode.claude.displayName == "CLAUDE")
        #expect(PanelMode.deepseek.displayName == "DEEPSEEK")
        #expect(PanelMode.auto.displayName == "AUTO")
        #expect(PanelMode.doom.isWebProvider == false)
        #expect(PanelMode.auto.isWebProvider == false)
        #expect(PanelMode.gemini.webProviderID == .gemini)
        #expect(PanelMode.chatgpt.webProviderID == .chatgpt)
        #expect(PanelMode.claude.webProviderID == .claude)
        #expect(PanelMode.deepseek.webProviderID == .deepseek)
    }

    @Test("PermissionLevel ordering and hierarchy")
    func testPermissionLevel() {
        #expect(PermissionLevel.readOnly < PermissionLevel.reversible)
        #expect(PermissionLevel.reversible < PermissionLevel.sensitive)
        #expect(PermissionLevel.readOnly.rawValue == 1)
        #expect(PermissionLevel.reversible.rawValue == 2)
        #expect(PermissionLevel.sensitive.rawValue == 3)
    }

    @Test("TaskPlanLimits validation and defaults")
    func testTaskPlanLimits() {
        let defaultLimits = TaskPlanLimits.default
        #expect(defaultLimits.maxSteps == 5)
        #expect(defaultLimits.timeoutSeconds == 60.0)
        #expect(defaultLimits.requireApprovalForSensitive == true)

        let customLimits = TaskPlanLimits(maxSteps: 10, timeoutSeconds: 30.0, requireApprovalForSensitive: false)
        #expect(customLimits.maxSteps == 10)
        #expect(customLimits.timeoutSeconds == 30.0)
        #expect(customLimits.requireApprovalForSensitive == false)
    }

    @Test("TaskStep status transitions")
    func testTaskStepStatus() {
        var step = TaskStep(
            id: UUID(),
            title: "Inspect Swift package",
            stepDescription: "Analyze Package.swift structure",
            toolName: "code_analysis",
            arguments: ["path": "Package.swift"],
            permissionLevel: .readOnly,
            status: .pending
        )
        #expect(step.status == .pending)
        #expect(step.result == nil)
        #expect(step.errorMessage == nil)

        step.status = .running
        #expect(step.status == .running)

        step.status = .completed
        step.result = "Target DOOM parsed"
        #expect(step.status == .completed)
        #expect(step.result == "Target DOOM parsed")
    }

    @Test("AutonomousTask progress and status transitions")
    func testAutonomousTask() {
        let step1 = TaskStep(
            id: UUID(),
            title: "Analyze",
            stepDescription: "Count text",
            toolName: "text_analysis",
            arguments: ["text": "hello"],
            permissionLevel: .readOnly,
            status: .completed,
            result: "Word count: 1"
        )
        let step2 = TaskStep(
            id: UUID(),
            title: "Format",
            stepDescription: "Draft greeting",
            toolName: "draft_preparation",
            arguments: ["content": "hello world"],
            permissionLevel: .reversible,
            status: .pending
        )

        var task = AutonomousTask(
            id: UUID(),
            goal: "Process greeting",
            steps: [step1, step2],
            currentStepIndex: 1,
            status: .executing
        )

        #expect(task.status == .executing)
        #expect(task.steps.count == 2)
        #expect(task.isTerminal == false)

        task.status = .completed
        #expect(task.status == .completed)
        #expect(task.isTerminal == true)
    }

    @Test("ApprovalRequest identification and serialization")
    func testApprovalRequest() throws {
        let request = ApprovalRequest(
            id: UUID(),
            toolName: "file_modification",
            reason: "Modify build configuration file",
            target: "Config/DOOM.xcconfig",
            expectedResult: "Updated configuration file"
        )

        #expect(request.toolName == "file_modification")
        #expect(request.target == "Config/DOOM.xcconfig")

        let encoded = try JSONEncoder().encode(request)
        let decoded = try JSONDecoder().decode(ApprovalRequest.self, from: encoded)
        #expect(decoded.id == request.id)
        #expect(decoded.toolName == request.toolName)
        #expect(decoded.target == request.target)
    }
}
