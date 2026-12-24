import XCTest
@testable import PomodoroCore

final class LabelTests: XCTestCase {
    func testAddTrimsAndSelects() {
        var settings = PomodoroSettings()
        settings.addLabel("  Problem \n sheets ")
        XCTAssertEqual(settings.labels, ["Problem sheets"])
        XCTAssertEqual(settings.currentLabel, "Problem sheets")
        settings.addLabel("   ")
        XCTAssertEqual(settings.labels, ["Problem sheets"])
    }

    func testAddingAnExistingNameSelectsIt() {
        var settings = PomodoroSettings()
        settings.addLabel("Thesis")
        settings.addLabel("Reading")
        settings.addLabel("thesis")
        XCTAssertEqual(settings.labels, ["Thesis", "Reading"])
        XCTAssertEqual(settings.currentLabel, "Thesis")
    }

    func testLongNamesAreCut() {
        var settings = PomodoroSettings()
        settings.addLabel(String(repeating: "a", count: 100))
        XCTAssertEqual(settings.labels.first?.count, PomodoroSettings.labelMaxLength)
    }

    func testRemovingTheCurrentLabelDeselectsIt() {
        var settings = PomodoroSettings()
        settings.addLabel("Thesis")
        settings.removeLabel("Thesis")
        XCTAssertEqual(settings.labels, [])
        XCTAssertNil(settings.currentLabel)
    }

    func testSettingsFromVersion1Point2Load() throws {
        let old = try JSONDecoder().decode(PomodoroSettings.self, from: Data(#"{"workMinutes":40}"#.utf8))
        XCTAssertEqual(old.labels, [])
        XCTAssertNil(old.currentLabel)
        XCTAssertTrue(old.goalEnabled)
        XCTAssertEqual(old.goal, .initial)
    }

    func testLabelsAndGoalRoundTrip() throws {
        var settings = PomodoroSettings()
        settings.addLabel("Thesis")
        settings.setGoal(sessions: 6, weekdays: [1, 7], now: Date(timeIntervalSince1970: 1_000_000))
        let data = try JSONEncoder().encode(settings.clamped())
        XCTAssertEqual(try JSONDecoder().decode(PomodoroSettings.self, from: data), settings)
    }

    func testCurrentLabelMustBeInTheList() {
        var settings = PomodoroSettings()
        settings.currentLabel = "Gone"
        XCTAssertNil(settings.clamped().currentLabel)
    }

    func testOldRecordsLoadWithoutALabelAndNewOnesRoundTrip() throws {
        let old = try JSONDecoder().decode(WorkRecord.self, from: Data(#"{"start":0,"seconds":1500,"completed":true}"#.utf8))
        XCTAssertNil(old.label)
        let new = WorkRecord(start: Date(timeIntervalSince1970: 1_000_000), seconds: 60, completed: true, label: "Thesis")
        XCTAssertEqual(try JSONDecoder().decode(WorkRecord.self, from: JSONEncoder().encode(new)), new)
    }

    func testTrimmedPendingWorkKeepsItsLabel() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        let pending = PendingWork(record: WorkRecord(start: start, seconds: 1500, completed: true, label: "Thesis"),
                                  phaseEnd: start + 1500)
        XCTAssertEqual(pending.resolve(now: start + 1520, idleSeconds: 60, threshold: 60),
                       WorkRecord(start: start, seconds: 1460, completed: true, label: "Thesis"))
    }

    func testWeekLabelsCoverTheLastWeekWithUnlabelledLast() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func record(_ label: String?, _ seconds: Int, daysAgo: Double = 0, completed: Bool = true) -> WorkRecord {
            WorkRecord(start: now - daysAgo * 86_400, seconds: seconds, completed: completed, label: label)
        }
        let records = [record("A", 100), record("B", 300), record("A", 250, daysAgo: 2, completed: false),
                       record(nil, 999), record("C", 999, daysAgo: 8)]
        XCTAssertEqual(FocusInsights.weekLabels(records: records, now: now), [
            LabelTime(label: "A", seconds: 350, sessions: 1),
            LabelTime(label: "B", seconds: 300, sessions: 1),
            LabelTime(label: nil, seconds: 999, sessions: 1),
        ])
    }

    func testWeekLabelsCanEndOnAnEarlierDay() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let records = [WorkRecord(start: now, seconds: 100, completed: true, label: "New"),
                       WorkRecord(start: now - 7 * 86_400, seconds: 200, completed: true, label: "Old")]
        XCTAssertEqual(FocusInsights.weekLabels(records: records, now: now - 7 * 86_400).map(\.label), ["Old"])
    }

    func testNewLabelsGetDifferentColorsThenReuse() {
        var settings = PomodoroSettings()
        for index in 0..<9 { settings.addLabel("L\(index)") }
        XCTAssertEqual((0..<9).map { settings.labelColors["L\($0)"] }, [0, 1, 2, 3, 4, 5, 6, 7, 0])
    }

    func testRemovedLabelKeepsItsColorAndFreesItForOthers() {
        var settings = PomodoroSettings()
        settings.addLabel("Thesis")
        settings.addLabel("Reading")
        settings.removeLabel("Thesis")
        XCTAssertEqual(settings.color(for: "Thesis").name, "Tomato")
        settings.addLabel("Lab")
        XCTAssertEqual(settings.color(for: "Lab").name, "Tomato")
        XCTAssertEqual(settings.color(for: nil), .none)
        XCTAssertEqual(settings.color(for: "Never added"), .none)
    }

    func testSetColorIgnoresUnknownLabelsAndColors() {
        var settings = PomodoroSettings()
        settings.addLabel("Thesis")
        settings.setColor(3, for: "Thesis")
        settings.setColor(99, for: "Thesis")
        settings.setColor(1, for: "Nope")
        XCTAssertEqual(settings.labelColors, ["Thesis": 3])
    }

    func testLabelsSavedBeforeColorsGetThemOnLoad() throws {
        let json = #"{"labels":["Thesis","Reading"],"currentLabel":"Reading"}"#
        let settings = try JSONDecoder().decode(PomodoroSettings.self, from: Data(json.utf8)).clamped()
        XCTAssertEqual(settings.labelColors, ["Thesis": 0, "Reading": 1])
        XCTAssertEqual(settings.currentLabel, "Reading")
    }
}
