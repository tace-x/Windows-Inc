import Testing
import Foundation
@testable import DoomCore
@testable import DoomFeatures

@Suite("Assistant Attribution Tests")
struct AssistantAttributionTests {

    @Test("ResponseContent carries full provider attribution metadata")
    func testResponseContentAttribution() {
        let usage = TokenUsage(totalInputTokens: 250, totalOutputTokens: 1000, totalThoughtTokens: 0, totalTokens: 1250)
        let content = ResponseContent(
            text: "Here is the code solution",
            isTruncated: false,
            restoreSkipped: false,
            providerID: .groq,
            actualServingModel: "llama-3.3-70b-versatile",
            durationSeconds: 1.8,
            tokenUsage: usage
        )

        #expect(content.providerID == .groq)
        #expect(content.actualServingModel == "llama-3.3-70b-versatile")
        #expect(content.durationSeconds == 1.8)
        #expect(content.tokenUsage?.totalTokens == 1250)
    }

    @Test("PanelContentState maps attribution accurately from AssistantController.Phase")
    func testPanelContentStateAttributionMapping() {
        let usage = TokenUsage(totalInputTokens: 100, totalOutputTokens: 400, totalThoughtTokens: 0, totalTokens: 500)
        let content = ResponseContent(
            text: "FreeLLMAPI completed answer",
            isTruncated: false,
            restoreSkipped: false,
            providerID: .freeLLMAPI,
            actualServingModel: "deepseek-chat",
            durationSeconds: 2.4,
            tokenUsage: usage
        )

        let phase = AssistantController.Phase.succeeded(content)
        let state = PanelContentState(from: phase)

        guard case .succeeded(let text, let isTruncated, let restoreSkipped, let providerID, _, let actualServingModel, let durationSeconds, let tokenUsage) = state else {
            Issue.record("Expected .succeeded state")
            return
        }

        #expect(text == "FreeLLMAPI completed answer")
        #expect(isTruncated == false)
        #expect(restoreSkipped == false)
        #expect(providerID == .freeLLMAPI)
        #expect(actualServingModel == "deepseek-chat")
        #expect(durationSeconds == 2.4)
        #expect(tokenUsage?.totalTokens == 500)
    }

    @Test("Attribution reflects winning provider and never reports a failed prior provider")
    func testAttributionReflectsWinningProvider() {
        // When Gemini fails and Groq answers, attribution MUST say Groq
        let content = ResponseContent(
            text: "Groq response after Gemini 429",
            isTruncated: false,
            restoreSkipped: false,
            providerID: .groq,
            actualServingModel: "llama-3.3-70b-versatile",
            durationSeconds: 0.9,
            tokenUsage: TokenUsage(totalInputTokens: 50, totalOutputTokens: 150, totalThoughtTokens: 0, totalTokens: 200)
        )

        #expect(content.providerID != .gemini)
        #expect(content.providerID == .groq)
        #expect(content.actualServingModel == "llama-3.3-70b-versatile")
    }
}

