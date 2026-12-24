import XCTest
@testable import PomodoroCore

final class GoalTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    /// October 2026: the 12th is a Monday, the 10th and 11th are a weekend.
    private func date(_ day: Int, _ hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour))!
    }

    private func sessions(_ count: Int, on day: Int, completed: Bool = true) -> [WorkRecord] {
        (0..<count).map { WorkRecord(start: date(day, 9 + $0), seconds: 1500, completed: completed) }
    }

    private let weekdaysOnly: Set<Int> = [2, 3, 4, 5, 6]

    private func progress(_ records: [WorkRecord], _ rules: [GoalRule], on day: Int) -> GoalProgress {
        GoalProgress(records: records, rules: rules, now: date(day, 20), calendar: calendar)
    }

    private func rule(_ sessions: Int, from: Date = .distantPast, weekdays: Set<Int>? = nil) -> GoalRule {
        GoalRule(from: from, sessions: sessions, weekdays: weekdays ?? weekdaysOnly)
    }

    func testNoRecords() {
        let result = progress([], [.initial], on: 12)
        XCTAssertEqual(result.todaySessions, 0)
        XCTAssertEqual(result.goal, 4)
        XCTAssertEqual(result.streak, 0)
        XCTAssertTrue(result.isActiveToday)
        XCTAssertEqual(result.fraction, 0)
    }

    func testUnfinishedSessionsDoNotCount() {
        let result = progress(sessions(1, on: 12) + sessions(3, on: 12, completed: false), [rule(2)], on: 12)
        XCTAssertEqual(result.todaySessions, 1)
        XCTAssertFalse(result.isMet)
        XCTAssertEqual(result.fraction, 0.5)
    }

    func testTodayBelowGoalKeepsYesterdaysStreak() {
        let records = sessions(2, on: 13) + sessions(2, on: 14) + sessions(1, on: 15)
        XCTAssertEqual(progress(records, [rule(2)], on: 15).streak, 2)
        XCTAssertEqual(progress(records + sessions(1, on: 15), [rule(2)], on: 15).streak, 3)
    }

    func testMissedActiveDayBreaksStreak() {
        let records = sessions(2, on: 12) + sessions(1, on: 13) + sessions(2, on: 14)
        XCTAssertEqual(progress(records, [rule(2)], on: 14).streak, 1)
    }

    func testDaysOffDoNotBreakStreak() {
        let records = sessions(2, on: 8) + sessions(2, on: 9) + sessions(2, on: 12)
        XCTAssertEqual(progress(records, [rule(2)], on: 12).streak, 3)
        XCTAssertEqual(progress(records, [rule(2, weekdays: Set(1...7))], on: 12).streak, 1)
        XCTAssertFalse(progress(records, [rule(2)], on: 11).isActiveToday)
        XCTAssertEqual(progress(records, [rule(2)], on: 11).streak, 2)
    }

    func testMeetingTheGoalOnADayOffAddsToStreak() {
        let records = sessions(2, on: 9) + sessions(2, on: 10) + sessions(2, on: 12)
        XCTAssertEqual(progress(records, [rule(2)], on: 12).streak, 3)
    }

    func testRaisingTheGoalKeepsTheEarlierStreak() {
        let records = sessions(2, on: 12) + sessions(2, on: 13) + sessions(2, on: 14)
        let rules = [rule(2), rule(4, from: date(14, 18))]
        let result = progress(records, rules, on: 14)
        XCTAssertEqual(result.goal, 4)
        XCTAssertFalse(result.isMet)
        XCTAssertEqual(result.streak, 2)
    }

    func testSetGoalReplacesTheSameDayAndKeepsOlderRules() {
        var settings = PomodoroSettings()
        settings.setGoal(sessions: 5, weekdays: weekdaysOnly, now: date(12, 9), calendar: calendar)
        settings.setGoal(sessions: 6, weekdays: weekdaysOnly, now: date(12, 10), calendar: calendar)
        settings.setGoal(sessions: 99, weekdays: [2], now: date(13), calendar: calendar)
        XCTAssertEqual(settings.goalRules.map(\.sessions), [4, 6, 24])
        XCTAssertEqual(settings.goal.weekdays, [2])
        settings.setGoal(sessions: 3, weekdays: [], now: date(14), calendar: calendar)
        XCTAssertEqual(settings.goal.sessions, 24)
    }
}
