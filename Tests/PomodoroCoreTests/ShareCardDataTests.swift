import XCTest
@testable import PomodoroCore

final class ShareCardDataTests: XCTestCase {
    func testWeekTotalsSessionsAndBestHours() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func at(_ day: Int, _ hour: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour))!
        }
        let now = at(10, 18)
        let records = [
            WorkRecord(start: at(10, 9), seconds: 1500, completed: true),
            WorkRecord(start: at(9, 9), seconds: 1500, completed: true),
            WorkRecord(start: at(8, 10), seconds: 1500, completed: true),
            WorkRecord(start: at(4, 9), seconds: 600, completed: false),
            WorkRecord(start: at(1, 9), seconds: 1500, completed: true),  // before the week; counts for best hours only
            WorkRecord(start: at(2, 20), seconds: 1500, completed: true), // before the week
        ]
        let data = ShareCardData(records: records, now: now, calendar: calendar)
        XCTAssertEqual(data.weekSeconds, 1500 * 3 + 600)
        XCTAssertEqual(data.weekSessions, 3)
        XCTAssertEqual(data.days.count, 7)
        XCTAssertEqual(data.days.last?.seconds, 1500)
        XCTAssertEqual(data.bestHoursStart, 9)
    }

    private func appRecords(now: Date, calendar: Calendar) -> [WorkRecord] {
        let start = calendar.date(byAdding: .hour, value: -3, to: now)!
        return [
            WorkRecord(start: start, seconds: 3000, completed: true,
                       apps: ["Xcode": 1200, "Figma": 700, "Slack": 500, "Safari": 300, "Notes": 200, "Mail": 100]),
        ]
    }

    func testAppsAreTheTopFiveWhenNothingIsHidden() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 18))!
        let data = ShareCardData(records: appRecords(now: now, calendar: calendar), now: now, calendar: calendar)
        XCTAssertEqual(data.apps.map(\.name), ["Xcode", "Figma", "Slack", "Safari", "Notes"])
        XCTAssertEqual(data.apps.first?.seconds, 1200)
    }

    func testHiddenAppsAreLeftOffWithoutPullingInTheSixth() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 18))!
        let data = ShareCardData(records: appRecords(now: now, calendar: calendar), now: now,
                                 hiddenApps: ["Slack", "Xcode"], calendar: calendar)
        XCTAssertEqual(data.apps.map(\.name), ["Figma", "Safari", "Notes"])
    }

    func testAppsEmptyWithoutAppData() {
        let now = Date()
        let data = ShareCardData(records: [WorkRecord(start: now, seconds: 1500, completed: true)], now: now)
        XCTAssertEqual(data.apps, [])
    }

    // MARK: Food label

    /// A week with one 1,000-second session, so 10 seconds in an app is 1%.
    private func week(apps: [String: Int], hiddenApps: Set<String> = []) -> ShareCardData {
        let now = Date()
        return ShareCardData(records: [WorkRecord(start: now, seconds: 1000, completed: true, apps: apps)], now: now, hiddenApps: hiddenApps)
    }

    func testPercentIsOfTheWholeWeek() {
        let data = week(apps: [:])
        XCTAssertEqual(data.percent(of: 1000), 100)
        XCTAssertEqual(data.percent(of: 336), 34)
        XCTAssertEqual(data.percent(of: 0), 0)
        XCTAssertEqual(ShareCardData(records: [], now: Date()).percent(of: 0), 0)
    }

    func testAppsUnderFivePercentAreTraces() {
        XCTAssertEqual(week(apps: ["Notion": 400, "Figma": 250, "Safari": 50, "Slack": 44]).smallPrint,
                       "INGREDIENTS: Notion 40%, Figma 25%, Safari 5%. May contain traces of Slack.")
        XCTAssertEqual(week(apps: ["Notion": 900, "Mail": 30, "Slack": 20, "Notes": 10]).smallPrint,
                       "INGREDIENTS: Notion 90%. May contain traces of Mail, Slack and Notes.")
    }

    func testNoTracesWhenEveryAppIsBigEnough() {
        XCTAssertEqual(week(apps: ["Notion": 600, "Figma": 400]).smallPrint, "INGREDIENTS: Notion 60%, Figma 40%.")
    }

    func testOnlyTraces() {
        XCTAssertEqual(week(apps: ["Mail": 30, "Slack": 20]).smallPrint, "May contain traces of Mail and Slack.")
    }

    func testHiddenAppsArentInTheSmallPrint() {
        XCTAssertEqual(week(apps: ["Notion": 600, "Figma": 350, "Slack": 20], hiddenApps: ["Figma", "Slack"]).smallPrint, "INGREDIENTS: Notion 60%.")
    }

    func testSmallPrintEndsWithTheBestHours() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let days = (1...6).map { calendar.date(from: DateComponents(year: 2026, month: 10, day: $0, hour: 9 + $0 % 2))! }
        let now = calendar.date(from: DateComponents(year: 2026, month: 10, day: 6, hour: 18))!
        func data(apps: [String: Int]) -> ShareCardData {
            ShareCardData(records: days.map { WorkRecord(start: $0, seconds: 1000, completed: true, apps: apps) }, now: now, calendar: calendar)
        }
        XCTAssertEqual(data(apps: ["Notion": 1000]).smallPrint, "INGREDIENTS: Notion 100%. Best enjoyed 9–11am.")
        XCTAssertEqual(data(apps: [:]).smallPrint, "Best enjoyed 9–11am.")
    }

    func testSmallPrintIsEmptyWithNothingToSay() {
        XCTAssertEqual(week(apps: [:]).smallPrint, "")
    }
}
