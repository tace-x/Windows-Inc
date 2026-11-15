import Foundation

public enum AnalyticsTimeFilter: String, CaseIterable, Sendable, Identifiable {
    case last24Hours = "Last 24 Hours"
    case last7Days = "Last 7 Days"
    case last30Days = "Last 30 Days"
    case allTime = "All Time"

    public var id: String { rawValue }
    public var displayName: String { rawValue }

    public func includes(date: Date, relativeTo now: Date = Date()) -> Bool {
        switch self {
        case .last24Hours:
            return date >= now.addingTimeInterval(-24 * 3600)
        case .last7Days:
            return date >= now.addingTimeInterval(-7 * 24 * 3600)
        case .last30Days:
            return date >= now.addingTimeInterval(-30 * 24 * 3600)
        case .allTime:
            return true
        }
    }
}
