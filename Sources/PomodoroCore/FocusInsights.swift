import Foundation

public struct LabelTime: Equatable, Identifiable {
    /// Nil for unlabelled sessions.
    public let label: String?
    public let seconds: Int
    public let sessions: Int
    public var id: String? { label }
}

public struct AppTime: Equatable, Identifiable {
    public let name: String
    public let seconds: Int
    public var id: String { name }

    public init(name: String, seconds: Int) {
        self.name = name
        self.seconds = seconds
    }
}

public enum FocusInsights {
    public static let minimumSessions = 5

    /// Start hour of the two-hour window in which the most completed sessions started; nil until there are enough.
    public static func bestHours(records: [WorkRecord], calendar: Calendar = .current) -> Int? {
        let completed = records.filter(\.completed)
        guard completed.count >= minimumSessions else { return nil }
        var counts = [Int](repeating: 0, count: 24)
        for record in completed { counts[calendar.component(.hour, from: record.start)] += 1 }
        var best = 0
        var bestScore = -1
        for hour in 0..<24 {
            let score = counts[hour] + counts[(hour + 1) % 24]
            if score > bestScore {
                best = hour
                bestScore = score
            }
        }
        return best
    }

    /// Apps with the most focus time over the 7 days ending on `now`.
    public static func topApps(records: [WorkRecord], now: Date, limit: Int = 5, calendar: Calendar = .current) -> [AppTime] {
        var totals: [String: Int] = [:]
        for record in lastWeek(of: records, now: now, calendar: calendar) {
            for (name, seconds) in record.apps ?? [:] { totals[name, default: 0] += seconds }
        }
        return ranked(totals, limit: limit).map { AppTime(name: $0.key, seconds: $0.value) }
    }

    /// Focus time per label over the 7 days ending on `now`, most first, with unlabelled time at the end.
    public static func weekLabels(records: [WorkRecord], now: Date, calendar: Calendar = .current) -> [LabelTime] {
        Dictionary(grouping: lastWeek(of: records, now: now, calendar: calendar), by: \.label)
            .map { label, records in
                LabelTime(label: label, seconds: records.reduce(0) { $0 + $1.seconds }, sessions: records.filter(\.completed).count)
            }
            .sorted { a, b in
                guard let first = a.label else { return false }
                guard let second = b.label else { return true }
                return a.seconds != b.seconds ? a.seconds > b.seconds : first < second
            }
    }

    private static func lastWeek(of records: [WorkRecord], now: Date, calendar: Calendar) -> [WorkRecord] {
        let firstDay = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now))!
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        return records.filter { calendar.startOfDay(for: $0.start) >= firstDay && $0.start < tomorrow }
    }

    private static func ranked(_ totals: [String: Int], limit: Int) -> [(key: String, value: Int)] {
        Array(totals.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(limit))
    }
}
