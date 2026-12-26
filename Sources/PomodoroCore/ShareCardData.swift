import Foundation

/// The numbers on the Instagram Story images. Apps are the Statistics top apps minus the ones the user hid.
public struct ShareCardData: Equatable {
    public let weekSeconds: Int
    public let weekSessions: Int
    public let days: [DayTotal]
    public let bestHoursStart: Int?
    public let apps: [AppTime]

    public init(records: [WorkRecord], now: Date, hiddenApps: Set<String> = [], calendar: Calendar = .current) {
        let summary = StatsSummary(records: records, now: now, calendar: calendar)
        let firstDay = summary.last7Days[0].day
        weekSeconds = summary.weekSeconds
        weekSessions = records.filter { $0.completed && calendar.startOfDay(for: $0.start) >= firstDay }.count
        days = summary.last7Days
        bestHoursStart = FocusInsights.bestHours(records: records, calendar: calendar)
        // Filter after taking the top 5 so the card only ever shows apps the user could see and untick.
        apps = FocusInsights.topApps(records: records, now: now, calendar: calendar).filter { !hiddenApps.contains($0.name) }
    }

    /// Part of the week's focus as a whole percentage.
    public func percent(of seconds: Int) -> Int {
        Int((100 * Double(seconds) / Double(max(weekSeconds, 1))).rounded())
    }

    /// What it says at the bottom of the food label. Apps are the ingredients, with those under 5% only traces.
    public var smallPrint: String {
        let ingredients = apps.filter { percent(of: $0.seconds) >= 5 }.map { "\($0.name) \(percent(of: $0.seconds))%" }
        let traces = apps.filter { percent(of: $0.seconds) < 5 }.map(\.name)
        var sentences: [String] = []
        if !ingredients.isEmpty { sentences.append("INGREDIENTS: \(ingredients.joined(separator: ", ")).") }
        if let last = traces.last {
            let others = traces.dropLast().joined(separator: ", ")
            sentences.append("May contain traces of \(others.isEmpty ? last : "\(others) and \(last)").")
        }
        if let start = bestHoursStart { sentences.append("Best enjoyed \(TimeFormat.hourRange(start: start)).") }
        return sentences.joined(separator: " ")
    }
}
