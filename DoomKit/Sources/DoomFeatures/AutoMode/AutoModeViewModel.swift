import Foundation

/// Backwards-compatible alias preserving existing call sites while `AutoTypingCoordinator`
/// serves as the application-lifetime coordinator outside the floating panel.
public typealias AutoModeViewModel = AutoTypingCoordinator
