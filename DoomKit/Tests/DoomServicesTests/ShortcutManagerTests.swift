import Testing
import Foundation
import DoomCore
@testable import DoomServices

@MainActor
@Suite("ShortcutManager Ownership, Thread Safety & Conflict Tests")
struct ShortcutManagerTests {

    private final class MockMonitor: ShortcutMonitoring {
        let events: AsyncStream<ShortcutEvent>
        private let continuation: AsyncStream<ShortcutEvent>.Continuation
        var status: ShortcutStatus
        var startCount = 0
        var stopCount = 0
        var refreshCount = 0

        init(status: ShortcutStatus) {
            self.status = status
            let (s, c) = AsyncStream<ShortcutEvent>.makeStream()
            self.events = s
            self.continuation = c
        }

        func start() { startCount += 1 }
        func stop() { stopCount += 1; continuation.finish() }
        func refreshAfterPermissionChange() { refreshCount += 1 }
    }

    @Test("ShortcutManager prevents duplicate monitor starts and handles stop idempotently")
    func testPreventsDuplicateMonitors() {
        let mock = MockMonitor(status: ShortcutStatus(activation: .active, panelToggle: .available))
        let manager = ShortcutManager(monitor: mock)

        manager.start()
        manager.start()
        manager.start()
        #expect(mock.startCount == 1)
        #expect(manager.currentSnapshot().isRunning == true)

        manager.stop()
        manager.stop()
        #expect(mock.stopCount == 1)
        #expect(manager.currentSnapshot().isRunning == false)
    }

    @Test("ShortcutManager ownership policy preserves external apps and DOOM Main Window")
    func testOwnershipAndConflictStrategy() async {
        let manager = ShortcutManager(monitor: MockMonitor(status: ShortcutStatus(activation: .active, panelToggle: .unavailable(status: -9878))))
        manager.start()

        // Concurrent non-MainActor reads of snapshot & ownership policy
        let snapshots = await withTaskGroup(of: ShortcutManagerSnapshot.self) { group in
            for _ in 0..<8 {
                group.addTask {
                    manager.currentSnapshot()
                }
            }
            var collected: [ShortcutManagerSnapshot] = []
            for await s in group { collected.append(s) }
            return collected
        }
        #expect(snapshots.count == 8)
        #expect(snapshots.allSatisfy { $0.isRunning && $0.conflictReport.hasConflicts })

        // Ownership rules
        #expect(manager.shouldOwnLocalCommandShortcut(isOwnApplication: true, isFloatingPanelKey: true, isSyntheticSelfCopy: false) == true)
        #expect(manager.shouldOwnLocalCommandShortcut(isOwnApplication: false, isFloatingPanelKey: false, isSyntheticSelfCopy: false) == false)
        #expect(manager.shouldOwnLocalCommandShortcut(isOwnApplication: true, isFloatingPanelKey: false, isSyntheticSelfCopy: false) == false)
        #expect(manager.shouldOwnLocalCommandShortcut(isOwnApplication: true, isFloatingPanelKey: true, isSyntheticSelfCopy: true) == false)

        // Conflict report accurately surfaces -9878 without crashing
        let report = manager.activeConflictReport()
        let toggleEntry = report.entries.first { $0.identifier == .togglePanel }
        #expect(toggleEntry?.isAvailable == false)
        #expect(toggleEntry?.conflictReason?.contains("-9878") == true)
    }
}
