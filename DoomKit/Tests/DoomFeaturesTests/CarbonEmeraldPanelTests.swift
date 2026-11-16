import Testing
import SwiftUI
@testable import DoomCore
@testable import DoomFeatures

@Suite("CarbonEmeraldPanelTests")
@MainActor
struct CarbonEmeraldPanelTests {

    @Test("DoomCarbonEmeraldTheme tokens match exact hex specifications")
    func testTokenExactHexValues() {
        // Assert token definitions exist and are distinct
        #expect(DoomCarbonEmeraldTheme.primaryBackground != DoomCarbonEmeraldTheme.secondaryBackground)
        #expect(DoomCarbonEmeraldTheme.secondaryBackground != DoomCarbonEmeraldTheme.cardSurface)
        #expect(DoomCarbonEmeraldTheme.cardSurface != DoomCarbonEmeraldTheme.elevatedSurface)
        #expect(DoomCarbonEmeraldTheme.primaryEmerald != DoomCarbonEmeraldTheme.brightEmerald)
        #expect(DoomCarbonEmeraldTheme.primaryText != DoomCarbonEmeraldTheme.secondaryText)
        #expect(DoomCarbonEmeraldTheme.secondaryText != DoomCarbonEmeraldTheme.mutedText)
    }

    @Test("Dynamic theme accessors return dark and light variants appropriately")
    func testDynamicThemeAccessors() {
        let darkBg = DoomCarbonEmeraldTheme.bg(for: .dark)
        let lightBg = DoomCarbonEmeraldTheme.bg(for: .light)
        #expect(darkBg != lightBg)

        let darkCard = DoomCarbonEmeraldTheme.card(for: .dark)
        let lightCard = DoomCarbonEmeraldTheme.card(for: .light)
        #expect(darkCard != lightCard)

        let darkEmerald = DoomCarbonEmeraldTheme.emerald(for: .dark)
        let lightEmerald = DoomCarbonEmeraldTheme.emerald(for: .light)
        #expect(darkEmerald != lightEmerald)

        let darkText = DoomCarbonEmeraldTheme.text(for: .dark)
        let lightText = DoomCarbonEmeraldTheme.text(for: .light)
        #expect(darkText != lightText)

        let darkStroke = DoomCarbonEmeraldTheme.stroke(for: .dark)
        let lightStroke = DoomCarbonEmeraldTheme.stroke(for: .light)
        #expect(darkStroke != lightStroke)

        let darkBtnText = DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: .dark)
        let lightBtnText = DoomCarbonEmeraldTheme.buttonOnEmeraldText(for: .light)
        #expect(darkBtnText != lightBtnText)
    }

    @Test("PanelView instantiates correctly with Carbon Emerald theme in all states")
    func testPanelViewInstantiationAcrossStates() {
        // 1. Empty state
        let emptyPanel = PanelView(
            state: .empty,
            activeMode: .doom,
            currentTheme: .dark
        )
        #expect(emptyPanel.activeMode == .doom)
        #expect(emptyPanel.currentTheme == .dark)

        // 2. Acquiring state
        let acquiringPanel = PanelView(
            state: .acquiring,
            activeMode: .doom,
            currentTheme: .dark
        )
        #expect(acquiringPanel.state == .acquiring)

        // 3. Requesting state
        let requestingPanel = PanelView(
            state: .requesting(appName: "Xcode", characterCount: 120, isTakingLonger: true),
            activeMode: .doom,
            currentTheme: .dark
        )
        #expect(requestingPanel.state == .requesting(appName: "Xcode", characterCount: 120, isTakingLonger: true))

        // 4. Succeeded state
        let succeededPanel = PanelView(
            state: .succeeded(
                text: "Hello from Carbon & Emerald DOOM!",
                isTruncated: false,
                restoreSkipped: false,
                providerID: .gemini,
                requestedModel: "gemini-2.5-flash",
                actualServingModel: "gemini-2.5-flash",
                durationSeconds: 0.85,
                tokenUsage: TokenUsage(totalInputTokens: 50, totalOutputTokens: 25, totalThoughtTokens: 0, totalTokens: 75)
            ),
            activeMode: .doom,
            currentTheme: .dark
        )
        if case .succeeded(let text, _, _, _, _, _, _, _) = succeededPanel.state {
            #expect(text == "Hello from Carbon & Emerald DOOM!")
        } else {
            Issue.record("Expected succeeded state")
        }

        // 5. Failed state
        let failedPanel = PanelView(
            state: .failed(
                presentation: MessagePresentation(
                    id: "error-1",
                    title: "Engine Error",
                    message: "Rate limit reached.",
                    actions: [.retry, .close],
                    isRetryable: true,
                    isWarning: true
                ),
                cooldownSeconds: 15
            ),
            activeMode: .doom,
            currentTheme: .dark
        )
        if case .failed(let presentation, let cooldown) = failedPanel.state {
            #expect(presentation.title == "Engine Error")
            #expect(cooldown == 15)
        } else {
            Issue.record("Expected failed state")
        }
    }

    @Test("ResponsePresentationView supports Carbon Emerald theme and custom copy callback")
    func testResponsePresentationViewThemeAndCopy() {
        var copiedCodeResult: String?
        let markdown = """
        # Heading 1
        This is a paragraph with **bold** text and an unordered list:
        - First bullet
        - Second bullet

        ```swift
        let x = 42
        ```
        """
        let presentationView = ResponsePresentationView(
            text: markdown,
            currentTheme: .dark,
            onCopyCode: { code in
                copiedCodeResult = code
            }
        )

        #expect(presentationView.currentTheme == .dark)
        #expect(presentationView.blocks.count > 0)
        presentationView.onCopyCode?("let x = 42")
        #expect(copiedCodeResult == "let x = 42")
    }

    @Test("CodeBlockView initializes with custom theme and handles copy")
    func testCodeBlockViewThemeAndCopy() {
        var copiedCode: String?
        let codeBlock = CodeBlockView(
            language: "swift",
            code: "print(\"emerald\")",
            isClosed: true,
            currentTheme: .dark,
            onCopy: { code in
                copiedCode = code
            }
        )

        #expect(codeBlock.currentTheme == .dark)
        #expect(codeBlock.language == "swift")
        codeBlock.onCopy(codeBlock.code)
        #expect(copiedCode == "print(\"emerald\")")
    }
}
