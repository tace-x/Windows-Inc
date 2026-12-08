import SwiftUI
import DoomCore
import DoomFeatures

@main
struct DOOMApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window(BrandIdentity.appName, id: "main") {
            MainWindowView(model: appDelegate.mainWindowModel)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 960, height: 680)

        MenuBarExtra {
            StatusMenuContent(
                statusText: appDelegate.menuStatusText,
                isPanelVisible: appDelegate.isPanelVisible,
                isPrivacyModeEnabled: appDelegate.panelController.isPrivacyModeEnabled,
                canAskSelection: false,
                panelOpacity: appDelegate.panelController.panelOpacity,
                onAskSelection: { appDelegate.handleAskSelection() },
                onTogglePanel: { appDelegate.togglePanel() },
                onResetOpacity: { appDelegate.resetPanelOpacity() },
                onOpenMainWindow: {
                    openWindow(id: "main")
                    appDelegate.openMainWindow()
                },
                onQuit: { appDelegate.quit() }
            )
            .task {
                appDelegate.openWindowAction = { [openWindow] in
                    openWindow(id: "main")
                    NSApp.activate()
                }
            }
        } label: {
            Image(BrandIdentity.menuBarIconName)
                .accessibilityLabel(BrandIdentity.appName)
        }
    }
}
