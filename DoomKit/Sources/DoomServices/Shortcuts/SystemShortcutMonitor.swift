import Foundation
import DoomCore
import OSLog
#if canImport(AppKit)
import AppKit
#endif
#if canImport(Carbon)
import Carbon
#endif

private func carbonHotKeyCallback(
    nextHandler: EventHandlerCallRef?,
    event: EventRef?,
    userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let userData = userData else { return noErr }
    let monitor = Unmanaged<SystemShortcutMonitor>.fromOpaque(userData).takeUnretainedValue()
    #if canImport(Carbon)
    let eventKind = event.map { GetEventKind($0) } ?? UInt32(kEventHotKeyPressed)
    var hotKeyID = EventHotKeyID()
    if let event = event {
        GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )
    }
    MainActor.assumeIsolated {
        monitor.handleCarbonHotKeyEvent(kind: eventKind, hotKeyID: hotKeyID.id)
    }
    #else
    MainActor.assumeIsolated {
        monitor.handleCarbonHotKey()
    }
    #endif
    return noErr
}

@MainActor
public final class SystemShortcutMonitor: ShortcutMonitoring {
    public let events: AsyncStream<ShortcutEvent>
    private let continuation: AsyncStream<ShortcutEvent>.Continuation

    public private(set) var status: ShortcutStatus

    private let permissions: any PermissionChecking
    private let pasteboardChangeCountProvider: @MainActor () -> Int
    public var isFloatingPanelKeyProvider: @MainActor () -> Bool
    /// Synchronous fast-path callback used to toggle/pause AUTO on the exact run-loop turn
    /// a Carbon hotkey fires so queued key events cannot execute after pausing.
    public var onAutoToggleImmediate: (@MainActor () -> Void)?
    private var recognizer = ChordRecognizer()

    #if canImport(AppKit)
    private var localMonitor: Any?
    private var globalMonitor: Any?
    #endif

    private static let panelHotKeyID: UInt32 = 1
    private static let ocrHotKeyID: UInt32 = 2
    private static let autoHotKeyID: UInt32 = 3

    #if canImport(Carbon)
    private var carbonHandlerRef: EventHandlerRef?
    private var panelHotKeyRef: EventHotKeyRef?
    private var ocrHotKeyRef: EventHotKeyRef?
    private var autoHotKeyRef: EventHotKeyRef?
    private var isDistributedObserverInstalled: Bool = false
    #endif

    private var cachedKeyCodeForC: UInt32 = KeyCodeResolver.fallbackKeyCodeC
    private var cachedKeyCodeForV: UInt32 = KeyCodeResolver.fallbackKeyCodeV
    private var lastCopyShortcutInstant: ContinuousClock.Instant = .now - .seconds(10)
    private var lastPasteShortcutInstant: ContinuousClock.Instant = .now - .seconds(10)
    private let commandShortcutDebounceDuration: Duration = .milliseconds(150)

    private var isStarted: Bool = false
    private let logger = Logger(subsystem: BrandIdentity.logSubsystem, category: "shortcuts")

    public init(
        permissions: any PermissionChecking,
        pasteboardChangeCountProvider: @escaping @MainActor () -> Int = { 0 },
        isFloatingPanelKeyProvider: @escaping @MainActor () -> Bool = { true }
    ) {
        self.permissions = permissions
        self.pasteboardChangeCountProvider = pasteboardChangeCountProvider
        self.isFloatingPanelKeyProvider = isFloatingPanelKeyProvider
        let (stream, cont) = AsyncStream<ShortcutEvent>.makeStream(bufferingPolicy: .bufferingNewest(16))
        self.events = stream
        self.continuation = cont

        let isTrusted = permissions.accessibilityState() == .granted
        self.status = ShortcutStatus(
            activation: isTrusted ? .active : .needsAccessibility,
            panelToggle: .available,
            ocrCapture: .available,
            autoToggle: .available
        )
    }

    public func start() {
        guard !isStarted else { return }
        isStarted = true

        refreshCommandKeyCodes()
        installMonitors()
        registerCarbonHotKey()
        installLayoutChangeObserver()
        updateStatus()
    }

    public func refreshAfterPermissionChange() {
        let isTrusted = permissions.accessibilityState() == .granted
        let previousState = status.activation

        if isTrusted && previousState != .active {
            // F-13: Reinstall global monitor when trust transitions to granted
            logger.notice("Accessibility granted while running. Reinstalling event monitors.")
            removeMonitors()
            installMonitors()
        }

        updateStatus()
    }

    public func stop() {
        guard isStarted else { return }
        isStarted = false

        isPanelHotKeyHeld = false
        isOCRHotKeyHeld = false
        isAutoHotKeyHeld = false
        removeMonitors()
        unregisterCarbonHotKey()
        removeLayoutChangeObserver()
        continuation.finish()
    }

    private func updateStatus() {
        let isTrusted = permissions.accessibilityState() == .granted
        self.status = ShortcutStatus(
            activation: isTrusted ? .active : .needsAccessibility,
            panelToggle: self.status.panelToggle,
            ocrCapture: self.status.ocrCapture,
            autoToggle: self.status.autoToggle
        )
    }

    // MARK: - Event Monitors (Chord Recognizer)

    private func installMonitors() {
        #if canImport(AppKit)
        // Local monitor (events directed to DOOM itself)
        if localMonitor == nil {
            localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] event in
                self?.handleEvent(event, isLocal: true)
                return event
            }
        }

        // Global monitor (events directed to other applications)
        if globalMonitor == nil {
            globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] event in
                self?.handleEvent(event, isLocal: false)
            }
        }
        #endif
    }

    private func removeMonitors() {
        #if canImport(AppKit)
        if let local = localMonitor {
            NSEvent.removeMonitor(local)
            localMonitor = nil
        }
        if let global = globalMonitor {
            NSEvent.removeMonitor(global)
            globalMonitor = nil
        }
        #endif
        recognizer.reset()
    }

    #if canImport(AppKit)
    private func handleEvent(_ event: NSEvent, isLocal: Bool) {
        // Privacy rule §3.5: Read ONLY event.type, modifierFlags, timestamp, and Command+C/V keyCode matching.
        // Never read characters or record arbitrary typing.
        switch event.type {
        case .flagsChanged:
            let snapshot = ModifierSnapshot(flags: event.modifierFlags)
            if recognizer.handle(event: .flagsChanged(snapshot), timestamp: event.timestamp) {
                logger.notice("Activation chord detected via flagsChanged release")
                continuation.yield(.activate(origin: .chord))
            }
        case .keyDown:
            if recognizer.handle(event: .keyDown, timestamp: event.timestamp) {
                continuation.yield(.activate(origin: .chord))
            }

            let sourceTag = event.cgEvent?.getIntegerValueField(.eventSourceUserData) ?? 0
            let relevantFlags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            handleCommandShortcutKeyDown(
                keyCode: UInt32(event.keyCode),
                isExactCommandOnly: relevantFlags == .command,
                isRepeat: event.isARepeat,
                eventSourceTag: sourceTag,
                isLocal: isLocal
            )
        default:
            break
        }
    }
    #endif

    func handleCommandShortcutKeyDown(
        keyCode: UInt32,
        isExactCommandOnly: Bool,
        isRepeat: Bool,
        eventSourceTag: Int64 = 0,
        isLocal: Bool = false
    ) {
        guard isExactCommandOnly, !isRepeat else { return }
        guard eventSourceTag != ClipboardFallbackHandler.syntheticCopyEventTag else { return }
        // Avoid treating DOOM's Main Window standard Edit copy/paste (e.g. API key field) as floating panel operations.
        if isLocal && !isFloatingPanelKeyProvider() {
            return
        }

        let now = ContinuousClock.now
        if keyCode == cachedKeyCodeForC {
            guard now - lastCopyShortcutInstant >= commandShortcutDebounceDuration else { return }
            lastCopyShortcutInstant = now
            let changeCountSnapshot = pasteboardChangeCountProvider()
            logger.notice("Command+C observed (local=\(isLocal, privacy: .public))")
            continuation.yield(.copyShortcut(initialChangeCount: changeCountSnapshot, isOwnApplication: isLocal))
        } else if keyCode == cachedKeyCodeForV {
            guard now - lastPasteShortcutInstant >= commandShortcutDebounceDuration else { return }
            lastPasteShortcutInstant = now
            logger.notice("Command+V observed (local=\(isLocal, privacy: .public))")
            continuation.yield(.pasteShortcut(isOwnApplication: isLocal))
        }
    }

    private func refreshCommandKeyCodes() {
        #if canImport(Carbon)
        cachedKeyCodeForC = KeyCodeResolver.currentKeyCodeForC().keyCode
        cachedKeyCodeForV = KeyCodeResolver.currentKeyCodeForV().keyCode
        #else
        cachedKeyCodeForC = KeyCodeResolver.fallbackKeyCodeC
        cachedKeyCodeForV = KeyCodeResolver.fallbackKeyCodeV
        #endif
    }

    // MARK: - Carbon HotKeys (Control + Shift + B, Control + M)

    private func registerCarbonHotKey() {
        #if canImport(Carbon)
        if carbonHandlerRef == nil {
            var eventTypes = [
                EventTypeSpec(
                    eventClass: OSType(kEventClassKeyboard),
                    eventKind: UInt32(kEventHotKeyPressed)
                ),
                EventTypeSpec(
                    eventClass: OSType(kEventClassKeyboard),
                    eventKind: UInt32(kEventHotKeyReleased)
                )
            ]

            let ptr = Unmanaged.passUnretained(self).toOpaque()
            let installStatus = InstallEventHandler(
                GetEventDispatcherTarget(),
                carbonHotKeyCallback,
                eventTypes.count,
                &eventTypes,
                ptr,
                &carbonHandlerRef
            )

            if installStatus != noErr {
                logger.error("Failed to install Carbon event handler with OSStatus: \(installStatus)")
                self.status = ShortcutStatus(
                    activation: self.status.activation,
                    panelToggle: .unavailable(status: installStatus),
                    ocrCapture: .unavailable(status: installStatus),
                    autoToggle: .unavailable(status: installStatus)
                )
                return
            }
        }

        unregisterOnlyHotKey()

        // 1. Panel Toggle (Control + Shift + B)
        let (panelKeyCode, panelDidFallback) = KeyCodeResolver.currentKeyCodeForB()
        if panelDidFallback {
            logger.info("Using layout fallback keycode for 'B'")
        }

        let panelHotKeyID = EventHotKeyID(signature: OSType(0x444F4F4D), id: Self.panelHotKeyID) // 'DOOM'
        let panelRegStatus = RegisterEventHotKey(
            panelKeyCode,
            UInt32(controlKey | shiftKey),
            panelHotKeyID,
            GetEventDispatcherTarget(),
            0,
            &panelHotKeyRef
        )
        let panelState: PanelShortcutState
        if panelRegStatus == noErr {
            panelState = .available
        } else {
            logger.error("RegisterEventHotKey (Control+Shift+B) failed with OSStatus: \(panelRegStatus)")
            panelState = .unavailable(status: panelRegStatus)
        }

        // 2. OCR Capture (Control + M)
        let (ocrKeyCode, ocrDidFallback) = KeyCodeResolver.currentKeyCodeForM()
        if ocrDidFallback {
            logger.info("Using layout fallback keycode for 'M'")
        }

        let ocrHotKeyID = EventHotKeyID(signature: OSType(0x444F4F4D), id: Self.ocrHotKeyID)
        let ocrRegStatus = RegisterEventHotKey(
            ocrKeyCode,
            UInt32(controlKey),
            ocrHotKeyID,
            GetEventDispatcherTarget(),
            0,
            &ocrHotKeyRef
        )
        let ocrState: PanelShortcutState
        if ocrRegStatus == noErr {
            ocrState = .available
        } else {
            logger.error("RegisterEventHotKey (Control+M) failed with OSStatus: \(ocrRegStatus)")
            ocrState = .unavailable(status: ocrRegStatus)
        }

        // 3. AUTO Toggle (Control + X)
        let (autoKeyCode, autoDidFallback) = KeyCodeResolver.currentKeyCodeForX()
        if autoDidFallback {
            logger.info("Using layout fallback keycode for 'X'")
        }

        let autoHotKeyID = EventHotKeyID(signature: OSType(0x444F4F4D), id: Self.autoHotKeyID)
        let autoRegStatus = RegisterEventHotKey(
            autoKeyCode,
            UInt32(controlKey),
            autoHotKeyID,
            GetEventDispatcherTarget(),
            0,
            &autoHotKeyRef
        )
        let autoState: PanelShortcutState
        if autoRegStatus == noErr {
            autoState = .available
        } else {
            logger.error("RegisterEventHotKey (Control+X) failed with OSStatus: \(autoRegStatus)")
            autoState = .unavailable(status: autoRegStatus)
        }

        self.status = ShortcutStatus(
            activation: self.status.activation,
            panelToggle: panelState,
            ocrCapture: ocrState,
            autoToggle: autoState
        )
        #endif
    }

    private func unregisterOnlyHotKey() {
        #if canImport(Carbon)
        if let ref = panelHotKeyRef {
            UnregisterEventHotKey(ref)
            panelHotKeyRef = nil
        }
        if let ref = ocrHotKeyRef {
            UnregisterEventHotKey(ref)
            ocrHotKeyRef = nil
        }
        if let ref = autoHotKeyRef {
            UnregisterEventHotKey(ref)
            autoHotKeyRef = nil
        }
        #endif
        isPanelHotKeyHeld = false
        isOCRHotKeyHeld = false
        isAutoHotKeyHeld = false
    }

    private func unregisterCarbonHotKey() {
        #if canImport(Carbon)
        unregisterOnlyHotKey()
        if let handler = carbonHandlerRef {
            RemoveEventHandler(handler)
            carbonHandlerRef = nil
        }
        #endif
    }

    private var isPanelHotKeyHeld: Bool = false
    private var isOCRHotKeyHeld: Bool = false
    private var isAutoHotKeyHeld: Bool = false
    private var lastPanelHotKeyInstant: ContinuousClock.Instant = .now - .seconds(10)
    private var lastOCRHotKeyInstant: ContinuousClock.Instant = .now - .seconds(10)
    private var lastAutoHotKeyInstant: ContinuousClock.Instant = .now - .seconds(10)
    private var lastHandoffInstant: ContinuousClock.Instant = .now - .seconds(10)
    private let hotKeyDebounceDuration: Duration = .milliseconds(300)

    func handleCarbonHotKeyEvent(kind: UInt32, hotKeyID: UInt32 = 1) {
        #if canImport(Carbon)
        if kind == UInt32(kEventHotKeyReleased) {
            if hotKeyID == Self.panelHotKeyID {
                isPanelHotKeyHeld = false
                logger.debug("Control+Shift+B hotkey released.")
            } else if hotKeyID == Self.ocrHotKeyID {
                isOCRHotKeyHeld = false
                logger.debug("Control+M hotkey released.")
            } else if hotKeyID == Self.autoHotKeyID {
                isAutoHotKeyHeld = false
                logger.debug("Control+X hotkey released.")
            }
            return
        }
        guard kind == UInt32(kEventHotKeyPressed) else { return }
        #endif

        let now = ContinuousClock.now

        if hotKeyID == Self.panelHotKeyID {
            if isPanelHotKeyHeld {
                logger.notice("Ignoring repeat Control+Shift+B press while key is held down")
                return
            }
            isPanelHotKeyHeld = true

            guard now - lastPanelHotKeyInstant >= hotKeyDebounceDuration else {
                logger.notice("Ignoring duplicate/rapid Control+Shift+B press within debounce window")
                return
            }
            lastPanelHotKeyInstant = now
            logger.notice("Control+Shift+B hotkey pressed. Toggling panel.")
            continuation.yield(.togglePanel)
        } else if hotKeyID == Self.ocrHotKeyID {
            if isOCRHotKeyHeld {
                logger.notice("Ignoring repeat Control+M press while key is held down")
                return
            }
            isOCRHotKeyHeld = true

            guard now - lastOCRHotKeyInstant >= hotKeyDebounceDuration else {
                logger.notice("Ignoring duplicate/rapid Control+M press within debounce window")
                return
            }
            lastOCRHotKeyInstant = now
            logger.notice("Control+M hotkey pressed. Activating OCR capture.")
            continuation.yield(.ocrCapture)
        } else if hotKeyID == Self.autoHotKeyID {
            if isAutoHotKeyHeld {
                logger.notice("Ignoring repeat Control+X press while key is held down")
                return
            }
            isAutoHotKeyHeld = true

            guard now - lastAutoHotKeyInstant >= hotKeyDebounceDuration else {
                logger.notice("Ignoring duplicate/rapid Control+X press within debounce window")
                return
            }
            lastAutoHotKeyInstant = now
            logger.notice("Control+X hotkey pressed. Toggling AUTO.")
            if let onAutoToggleImmediate {
                onAutoToggleImmediate()
            } else {
                continuation.yield(.toggleAuto)
            }
        }
    }

    public func handleMasterCopyShortcut() {
        let now = ContinuousClock.now
        guard now - lastHandoffInstant >= hotKeyDebounceDuration else {
            logger.notice("Ignoring duplicate/rapid master copy press within debounce window")
            return
        }
        lastHandoffInstant = now
        logger.notice("Master Copy shortcut triggered.")
        continuation.yield(.masterCopy)
    }

    public func handleHandoffShortcut() {
        handleMasterCopyShortcut()
    }

    func handleCarbonHotKey() {
        let now = ContinuousClock.now
        guard now - lastPanelHotKeyInstant >= hotKeyDebounceDuration else {
            logger.notice("Ignoring duplicate/rapid Control+Shift+B press within debounce window")
            return
        }
        lastPanelHotKeyInstant = now
        logger.notice("Control+Shift+B hotkey pressed. Toggling panel.")
        continuation.yield(.togglePanel)
    }

    func handleCarbonHotKeyRelease() {
        isPanelHotKeyHeld = false
    }

    // MARK: - Keyboard Layout Change Notification

    private func installLayoutChangeObserver() {
        #if canImport(Carbon)
        guard !isDistributedObserverInstalled else { return }
        isDistributedObserverInstalled = true

        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleLayoutChanged()
            }
        }
        #endif
    }

    private func removeLayoutChangeObserver() {
        #if canImport(Carbon)
        guard isDistributedObserverInstalled else { return }
        isDistributedObserverInstalled = false
        DistributedNotificationCenter.default().removeObserver(
            self,
            name: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil
        )
        #endif
    }

    private func handleLayoutChanged() {
        logger.info("Keyboard input source changed. Re-resolving shortcut key codes and hotkeys.")
        refreshCommandKeyCodes()
        registerCarbonHotKey()
    }
}
