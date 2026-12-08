import SwiftUI
import DoomCore

public struct StatusMenuContent: View {
    public let statusText: String
    public let isPanelVisible: Bool
    public let isPrivacyModeEnabled: Bool
    public let canAskSelection: Bool
    public let panelOpacity: Double
    public let onAskSelection: () -> Void
    public let onTogglePanel: () -> Void
    public let onResetOpacity: () -> Void
    public let onOpenMainWindow: () -> Void
    public let onQuit: () -> Void

    public init(
        statusText: String,
        isPanelVisible: Bool,
        isPrivacyModeEnabled: Bool = false,
        canAskSelection: Bool = false,
        panelOpacity: Double = 1.0,
        onAskSelection: @escaping () -> Void = {},
        onTogglePanel: @escaping () -> Void = {},
        onResetOpacity: @escaping () -> Void = {},
        onOpenMainWindow: @escaping () -> Void = {},
        onQuit: @escaping () -> Void = {}
    ) {
        self.statusText = statusText
        self.isPanelVisible = isPanelVisible
        self.isPrivacyModeEnabled = isPrivacyModeEnabled
        self.canAskSelection = canAskSelection
        self.panelOpacity = panelOpacity
        self.onAskSelection = onAskSelection
        self.onTogglePanel = onTogglePanel
        self.onResetOpacity = onResetOpacity
        self.onOpenMainWindow = onOpenMainWindow
        self.onQuit = onQuit
    }

    public var body: some View {
        Group {
            // Status line (disabled item)
            Button(statusText) {}
                .disabled(true)

            Divider()

            Button("Ask \(BrandIdentity.appName) About Selection") {
                onAskSelection()
            }
            .disabled(!canAskSelection)

            Button(isPanelVisible ? "Hide Panel" : "Show Panel") {
                onTogglePanel()
            }

            if panelOpacity < 1.0 {
                Button("Reset Panel Opacity (100%)") {
                    onResetOpacity()
                }
            }

            Divider()

            Button("Open \(BrandIdentity.appName)…") {
                onOpenMainWindow()
            }

            Button("Quit \(BrandIdentity.appName)") {
                onQuit()
            }
            .keyboardShortcut("q", modifiers: [.command])
        }
    }
}
