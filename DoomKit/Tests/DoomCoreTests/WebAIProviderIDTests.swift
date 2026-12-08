import Testing
import Foundation
@testable import DoomCore

@Suite("WebAI Provider Domain & URL Classification Tests")
struct WebAIProviderIDTests {

    @Test("Official provider URLs match canonical endpoints")
    func testOfficialURLs() {
        #expect(WebAIProviderID.gemini.officialURLString == "https://gemini.google.com/")
        #expect(WebAIProviderID.chatgpt.officialURLString == "https://chatgpt.com/")
        #expect(WebAIProviderID.claude.officialURLString == "https://claude.ai/")
        #expect(WebAIProviderID.deepseek.officialURLString == "https://chat.deepseek.com/")
    }

    @Test("Each non-Gemini provider has a unique persistent data store identifier")
    func testPersistentStoreIsolationIdentifiers() {
        #expect(WebAIProviderID.gemini.persistentDataStoreIdentifier == nil)
        let nonGeminiIDs = [
            WebAIProviderID.chatgpt.persistentDataStoreIdentifier,
            WebAIProviderID.claude.persistentDataStoreIdentifier,
            WebAIProviderID.deepseek.persistentDataStoreIdentifier
        ].compactMap { $0 }

        #expect(nonGeminiIDs.count == 3)
        #expect(Set(nonGeminiIDs).count == 3)
    }

    @Test("URL classification detects sign-in flows, challenges, and workspaces without cookie inspection")
    func testURLClassification() throws {
        let googleAuth = try #require(URL(string: "https://accounts.google.com/v3/signin"))
        #expect(WebAIProviderID.gemini.classifyURL(googleAuth) == .signInFlow(host: "accounts.google.com"))

        let chatgptAuth = try #require(URL(string: "https://auth.openai.com/authorize"))
        #expect(WebAIProviderID.chatgpt.classifyURL(chatgptAuth) == .signInFlow(host: "auth.openai.com"))

        let claudeLogin = try #require(URL(string: "https://claude.ai/login"))
        #expect(WebAIProviderID.claude.classifyURL(claudeLogin) == .signInFlow(host: "claude.ai"))

        let deepseekLogin = try #require(URL(string: "https://chat.deepseek.com/sign_in"))
        #expect(WebAIProviderID.deepseek.classifyURL(deepseekLogin) == .signInFlow(host: "chat.deepseek.com"))

        let challengeURL = try #require(URL(string: "https://chatgpt.com/cdn-cgi/challenge-platform/h/g"))
        #expect(WebAIProviderID.chatgpt.classifyURL(challengeURL) == .compatibilityChallenge)

        let workspaceURL = try #require(URL(string: "https://claude.ai/new"))
        #expect(WebAIProviderID.claude.classifyURL(workspaceURL) == .workspace)
    }
}
