import Testing
import Foundation
import DoomCore
@testable import DoomServices

@MainActor
struct GeminiHandoffShortcutTests {
    final class MockPerms: PermissionChecking, @unchecked Sendable {
        func accessibilityState() -> PermissionState { .granted }
        func isAccessibilityGranted() -> Bool { true }
        func requestAccessibility() {}
        func openAccessibilitySettings() {}
    }

    @Test("SystemShortcutMonitor yields geminiHandoff event")
    func handoffEventYielding() async throws {
        let monitor = SystemShortcutMonitor(permissions: MockPerms())

        let task = Task { @MainActor () -> [ShortcutEvent] in
            var received: [ShortcutEvent] = []
            for await event in monitor.events {
                received.append(event)
                if received.count >= 1 {
                    break
                }
            }
            return received
        }

        try await Task.sleep(for: .milliseconds(50))
        monitor.handleHandoffShortcut()

        let events = await task.value
        #expect(events.count == 1)
        #expect(events.first == .geminiHandoff)
    }

    @Test("SystemShortcutMonitor debounces duplicate handoff triggers within 300ms")
    func handoffDebouncing() async throws {
        let monitor = SystemShortcutMonitor(permissions: MockPerms())

        let task = Task { @MainActor () -> [ShortcutEvent] in
            var received: [ShortcutEvent] = []
            for await event in monitor.events {
                received.append(event)
                if received.count >= 2 {
                    break
                }
            }
            return received
        }

        try await Task.sleep(for: .milliseconds(50))
        monitor.handleHandoffShortcut()
        // Immediate second trigger within debounce window
        monitor.handleHandoffShortcut()

        // Wait a small delay
        try await Task.sleep(for: .milliseconds(50))

        // Cancel task if only 1 event arrived
        task.cancel()
        let events = await task.result
        if case .success(let list) = events {
            #expect(list.count == 1)
        }
    }
}
