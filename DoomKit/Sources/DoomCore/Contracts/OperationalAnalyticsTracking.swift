import Foundation

/// Protocol for recording and querying operational analytics and routing telemetry.
/// STRICT PRIVACY: Tracks only operational metrics (latency, token count, provider IDs, failure categories).
/// Zero prompt text, zero response content, zero window or application metadata.
public protocol OperationalAnalyticsTracking: Sendable {
    /// Records a completed or failed request event.
    func record(event: OperationalEvent) async

    /// Records a routing and failover event.
    func recordRouting(event: RoutingEvent) async

    /// Fetches all recorded operational events (most recent first).
    func fetchEvents() async -> [OperationalEvent]

    /// Fetches all recorded routing events (most recent first).
    func fetchRoutingEvents() async -> [RoutingEvent]

    /// Clears all recorded analytics and routing events.
    func clear() async
}

