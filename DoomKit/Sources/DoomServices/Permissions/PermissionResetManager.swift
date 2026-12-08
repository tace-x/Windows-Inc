import Foundation
import DoomCore
#if canImport(CoreGraphics)
import CoreGraphics
#endif

public final class PermissionResetManager: PermissionResetting, Sendable {
    public let bundleID: String
    public let executablePath: String
    public let permissionChecker: any PermissionChecking

    public init(
        bundleID: String,
        executablePath: String = "/usr/bin/tccutil",
        permissionChecker: any PermissionChecking = SystemPermissionChecker()
    ) {
        self.bundleID = bundleID
        self.executablePath = executablePath
        self.permissionChecker = permissionChecker
    }

    public func inspectPermissions() async -> [ManagedPermissionItem] {
        var items: [ManagedPermissionItem] = []

        // 1. Accessibility (using designated PermissionChecking provider)
        let accState = permissionChecker.accessibilityState()
        let accessibilityStatus: DetailedPermissionStatus = (accState == .granted) ? .granted : .notGranted

        items.append(
            ManagedPermissionItem(
                id: "accessibility",
                service: "Accessibility",
                displayName: "Accessibility",
                whyNeeded: "Acquires selected text from foreground macOS applications for instant AI answers and Smart Copy shortcuts.",
                status: accessibilityStatus,
                canReset: true,
                reauthorizationGuide: "Trigger selection or shortcut, then toggle \(BrandIdentity.appName) ON in System Settings > Privacy & Security > Accessibility.",
                settingsURLString: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
            )
        )

        // 2. Screen Recording / Window Capture
        let screenCaptureStatus: DetailedPermissionStatus
        #if canImport(CoreGraphics)
        screenCaptureStatus = CGPreflightScreenCaptureAccess() ? .granted : .notGranted
        #else
        screenCaptureStatus = .statusUnavailable
        #endif

        items.append(
            ManagedPermissionItem(
                id: "screenCapture",
                service: "ScreenCapture",
                displayName: "Screen Recording",
                whyNeeded: "Captures selected screen regions for OCR to clipboard (Control+M) and detects active screen sharing for display privacy.",
                status: screenCaptureStatus,
                canReset: true,
                reauthorizationGuide: "Toggle \(BrandIdentity.appName) ON in System Settings > Privacy & Security > Screen & System Audio Recording.",
                settingsURLString: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
            )
        )

        // 3. Input Monitoring (ListenEvent)
        items.append(
            ManagedPermissionItem(
                id: "inputMonitoring",
                service: "ListenEvent",
                displayName: "Input Monitoring",
                whyNeeded: "Permits global keyboard chord and shortcut observation (fn + Control + Option, Control+Shift+B, Control+M, Command+C/V) when running in background.",
                status: .requiresUserAction,
                canReset: true,
                reauthorizationGuide: "If global shortcuts are unresponsive, verify \(BrandIdentity.appName) is listed in System Settings > Privacy & Security > Input Monitoring.",
                settingsURLString: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
            )
        )

        // 4. Automation (AppleEvents)
        items.append(
            ManagedPermissionItem(
                id: "automation",
                service: "AppleEvents",
                displayName: "Automation (Apple Events)",
                whyNeeded: "Allows autonomous intelligence tasks to communicate with scriptable macOS applications when requested.",
                status: .notDetermined,
                canReset: true,
                reauthorizationGuide: "Click Allow on macOS authorization dialogs during automated multi-application actions.",
                settingsURLString: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
            )
        )

        return items
    }

    public func resetPermission(service: String) async -> PermissionResetResult {
        await executeTCCReset(service: service)
    }

    public func resetAllPermissions() async -> PermissionResetResult {
        await executeTCCReset(service: "All")
    }

    private func executeTCCReset(service: String) async -> PermissionResetResult {
        let path = self.executablePath
        let bID = self.bundleID

        return await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = ["reset", service, bID]

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe

            process.terminationHandler = { proc in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let rawOutput = String(data: data, encoding: .utf8) ?? ""
                let cleanOutput = rawOutput.trimmingCharacters(in: .whitespacesAndNewlines)
                let exitCode = proc.terminationStatus
                let isSuccess = (exitCode == 0)

                let result = PermissionResetResult(
                    service: service,
                    exitCode: exitCode,
                    output: cleanOutput.isEmpty ? (isSuccess ? "Command completed successfully." : "Process returned code \(exitCode).") : cleanOutput,
                    isSuccess: isSuccess
                )
                continuation.resume(returning: result)
            }

            do {
                try process.run()
            } catch {
                let result = PermissionResetResult(
                    service: service,
                    exitCode: -1,
                    output: "Failed to launch \(path): \(error.localizedDescription)",
                    isSuccess: false
                )
                continuation.resume(returning: result)
            }
        }
    }
}
