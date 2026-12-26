import XCTest
@testable import PomodoroCore

final class DayLogTests: XCTestCase {
    private func calendar(_ zone: String = "UTC") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0, zone: String = "UTC") -> Date {
        calendar(zone).date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute))!
    }

    private func block(_ start: Double, _ length: Double) -> DayLog.Block {
        DayLog.Block(start: start, length: length, label: nil, completed: true)
    }

    func testWeekPlacesSessionsOnTheirDayInOrder() {
        let records = [
            WorkRecord(start: date(12, 14), seconds: 900, completed: false),
            WorkRecord(start: date(12, 10, 30), seconds: 1800, completed: true, label: "Thesis"),
            WorkRecord(start: date(6, 9), seconds: 1500, completed: true),
            WorkRecord(start: date(5, 9), seconds: 1500, completed: true), // 7 days ago
        ]
        let week = DayLog.week(records: records, now: date(12, 18), calendar: calendar())
        XCTAssertEqual(week.map(\.day), (6...12).map { date($0, 0) })
        XCTAssertEqual(week.map(\.seconds), [1500, 0, 0, 0, 0, 0, 2700])
        XCTAssertEqual(week[6].blocks, [
            DayLog.Block(start: 10.5, length: 0.5, label: "Thesis", completed: true, record: 1),
            DayLog.Block(start: 14, length: 0.25, label: nil, completed: false, record: 0),
        ])
    }

    func testKnowsWhenTheDayHasChanged() {
        let today = DayLog.week(records: [], now: date(12, 23, 59), calendar: calendar())[6]
        XCTAssertTrue(today.isToday(now: date(12, 0), calendar: calendar()))
        XCTAssertTrue(today.isToday(now: date(12, 23, 59), calendar: calendar()))
        XCTAssertFalse(today.isToday(now: date(13, 0), calendar: calendar()))
        XCTAssertFalse(today.isToday(now: date(15, 12), calendar: calendar()))
        // Same moment, but the Mac has moved to a place where it's already tomorrow.
        XCTAssertFalse(today.isToday(now: date(12, 23, 59), calendar: calendar("Asia/Seoul")))
    }

    func testClockTimeHoldsWhenTheClocksChange() {
        // UK clocks go back at 2am on 25 October 2026.
        XCTAssertEqual(DayLog.hour(of: date(25, 10, 30, zone: "Europe/London"), calendar: calendar("Europe/London")), 10.5)
    }

    func testSessionPastMidnightIsCutAtMidnight() {
        XCTAssertEqual(block(23.75, 0.5).end, 24)
    }

    func testAxisDefaultsToNineToSixAndStretches() {
        XCTAssertEqual(HourAxis(blocks: [], hours: 9...18).ticks, [9, 12, 15, 18])
        let wide = HourAxis(blocks: [block(7.5, 0.4), block(21.8, 0.4)], hours: 9...18)
        XCTAssertEqual([wide.start, wide.end], [7, 23])
        XCTAssertEqual(wide.ticks, [7, 11, 15, 19, 23])
        let full = HourAxis(blocks: [block(0.2, 0.4), block(23.75, 0.5)], hours: 9...18)
        XCTAssertEqual(full.ticks, [0, 6, 12, 18, 24])
    }

    func testAxisUsesTheWorkingHours() {
        let night = HourAxis(blocks: [block(19, 0.5)], hours: 18...24)
        XCTAssertEqual([night.start, night.end], [18, 24])
        XCTAssertEqual(HourAxis(blocks: [block(7.2, 0.5)], hours: 10...16).ticks, [7, 10, 13, 16])
    }

    func testTicksStayFewAndLabelTheEndWhenTheyCan() {
        func ticks(_ hours: ClosedRange<Int>) -> [Int] { HourAxis(blocks: [], hours: hours).ticks }
        XCTAssertEqual(ticks(9...10), [9, 10])
        XCTAssertEqual(ticks(8...18), [8, 13, 18])
        XCTAssertEqual(ticks(9...17), [9, 11, 13, 15, 17])
        XCTAssertEqual(ticks(9...20), [9, 12, 15, 18]) // 11 hours don't divide evenly
        for start in 0..<24 {
            for end in (start + 1)...24 {
                let count = ticks(start...end).count
                XCTAssertTrue((2...5).contains(count), "\(start)-\(end): \(count)")
            }
        }
    }

    func testFractionIsClamped() {
        let axis = HourAxis(blocks: [], hours: 9...18)
        XCTAssertEqual(axis.fraction(9), 0)
        XCTAssertEqual(axis.fraction(13.5), 0.5)
        XCTAssertEqual(axis.fraction(3), 0)
        XCTAssertEqual(axis.fraction(20), 1)
    }

    func testHourNames() {
        XCTAssertEqual([0, 9, 12, 18, 24].map(TimeFormat.hour), ["12am", "9am", "12pm", "6pm", "12am"])
    }

    func testEngineReportsWhenThePhaseStarted() {
        let engine = TimerEngine()
        XCTAssertNil(engine.currentPhaseStart)
        engine.start(settings: PomodoroSettings(), now: date(12, 9))
        XCTAssertEqual(engine.currentPhaseStart, date(12, 9))
        engine.stop(now: date(12, 10))
        XCTAssertNil(engine.currentPhaseStart)
    }
}
