import Foundation

/// A daily goal and the weekdays it applies to, in force from `from` until the next rule.
/// Rules are kept so raising the goal today doesn't rewrite the streak earned under the old one.
public struct GoalRule: Codable, Equatable {
    public let from: Date
    public let sessions: Int
    /// `Calendar` weekday numbers: 1 = Sunday … 7 = Saturday.
    public let weekdays: Set<Int>

    public init(from: Date, sessions: Int, weekdays: Set<Int>) {
        self.from = from
        self.sessions = sessions
        self.weekdays = weekdays
    }

    /// 4 sessions, Monday to Friday; applies until the user changes it.
    public static let initial = GoalRule(from: .distantPast, sessions: 4, weekdays: [2, 3, 4, 5, 6])
}

public struct GoalProgress: Equatable {
    public let todaySessions: Int
    public let goal: Int
    /// False on a day off.
    public let isActiveToday: Bool
    /// Days in a row that met the goal. Today only adds to it, and a day off never breaks it.
    public let streak: Int

    public var fraction: Double { min(Double(todaySessions) / Double(max(goal, 1)), 1) }
    public var isMet: Bool { todaySessions >= goal }

    /// Only completed sessions count, toward the day they started.
    public init(records: [WorkRecord], rules: [GoalRule], now: Date, calendar: Calendar = .current) {
        var sessionsByDay: [Date: Int] = [:]
        for record in records where record.completed {
            sessionsByDay[calendar.startOfDay(for: record.start), default: 0] += 1
        }
        let ordered = rules.sorted { $0.from < $1.from }
        func rule(on day: Date) -> GoalRule {
            ordered.last { calendar.startOfDay(for: $0.from) <= day } ?? ordered.first ?? .initial
        }

        let today = calendar.startOfDay(for: now)
        let current = rule(on: today)
        todaySessions = sessionsByDay[today] ?? 0
        goal = current.sessions
        isActiveToday = current.weekdays.contains(calendar.component(.weekday, from: today))

        var count = todaySessions >= current.sessions ? 1 : 0
        if let firstDay = sessionsByDay.keys.min() {
            var day = calendar.date(byAdding: .day, value: -1, to: today)!
            while day >= firstDay {
                let dayRule = rule(on: day)
                if (sessionsByDay[day] ?? 0) >= dayRule.sessions {
                    count += 1
                } else if dayRule.weekdays.contains(calendar.component(.weekday, from: day)) {
                    break
                }
                day = calendar.date(byAdding: .day, value: -1, to: day)!
            }
        }
        streak = count
    }
}
