import Foundation
import DoomCore

/// Actor-isolated, thread-safe operational analytics store.
/// Caps stored events at 500 to maintain minimal memory footprint.
/// STRICT PRIVACY: Stores only operational telemetry (timestamps, provider IDs, latencies, tokens).
/// Zero prompt or response text is ever accepted or stored.
public actor AnalyticsStore: OperationalAnalyticsTracking {
    private let maxEventCount: Int
    private let userDefaults: UserDefaults?
    private let operationalStorageKey = "doom_operational_events_v1"
    private let routingStorageKey = "doom_routing_events_v1"

    private var operationalEvents: [OperationalEvent]
    private var routingEvents: [RoutingEvent]

    public init(
        maxEventCount: Int = 500,
        userDefaults: UserDefaults? = .standard
    ) {
        self.maxEventCount = maxEventCount
        self.userDefaults = userDefaults

        if let userDefaults,
           let data = userDefaults.data(forKey: operationalStorageKey),
           let decoded = try? JSONDecoder().decode([OperationalEvent].self, from: data) {
            self.operationalEvents = decoded
        } else {
            self.operationalEvents = []
        }

        if let userDefaults,
           let data = userDefaults.data(forKey: routingStorageKey),
           let decoded = try? JSONDecoder().decode([RoutingEvent].self, from: data) {
            self.routingEvents = decoded
        } else {
            self.routingEvents = []
        }
    }

    public func record(event: OperationalEvent) {
        operationalEvents.insert(event, at: 0)
        if operationalEvents.count > maxEventCount {
            operationalEvents = Array(operationalEvents.prefix(maxEventCount))
        }
        persistOperationalEvents()
    }

    public func recordRouting(event: RoutingEvent) {
        routingEvents.insert(event, at: 0)
        if routingEvents.count > maxEventCount {
            routingEvents = Array(routingEvents.prefix(maxEventCount))
        }
        persistRoutingEvents()
    }

    public func fetchEvents() -> [OperationalEvent] {
        operationalEvents
    }

    public func fetchRoutingEvents() -> [RoutingEvent] {
        routingEvents
    }

    public func summary(for filter: AnalyticsTimeFilter, relativeTo date: Date = Date()) -> AnalyticsSummary {
        AnalyticsSummary.compute(from: operationalEvents, filter: filter, now: date)
    }

    public func clear() {
        operationalEvents.removeAll()
        routingEvents.removeAll()
        userDefaults?.removeObject(forKey: operationalStorageKey)
        userDefaults?.removeObject(forKey: routingStorageKey)
    }

    // MARK: - Private Persistence

    private func persistOperationalEvents() {
        guard let userDefaults else { return }
        if let data = try? JSONEncoder().encode(operationalEvents) {
            userDefaults.set(data, forKey: operationalStorageKey)
        }
    }

    private func persistRoutingEvents() {
        guard let userDefaults else { return }
        if let data = try? JSONEncoder().encode(routingEvents) {
            userDefaults.set(data, forKey: routingStorageKey)
        }
    }
}

