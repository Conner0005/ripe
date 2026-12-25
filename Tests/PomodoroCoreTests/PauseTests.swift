import XCTest
@testable import PomodoroCore

final class PauseTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000) // 08:00 UTC

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func startedEngine() -> TimerEngine {
        var settings = PomodoroSettings()
        settings.workMinutes = 25
        settings.repeats = 2
        let engine = TimerEngine()
        engine.start(settings: settings, now: t0)
        return engine
    }

    private func logged(_ events: [EngineEvent]) -> WorkRecord? {
        for case .workLogged(let record) in events { return record }
        return nil
    }

    private func span(_ start: Double, _ seconds: Int) -> FocusSpan { FocusSpan(start: t0 + start, seconds: seconds) }

    func testUnbrokenSessionsStoreNoSpans() {
        XCTAssertEqual(logged(startedEngine().tick(now: t0 + 1500)), WorkRecord(start: t0, seconds: 1500, completed: true))
    }

    func testPausedSessionRecordsWhenFocusHappened() {
        let engine = startedEngine()
        engine.pause(reason: .user, now: t0 + 600)
        engine.resume(now: t0 + 1800)
        engine.pause(reason: .user, now: t0 + 2100)
        engine.resume(now: t0 + 2400)
        let record = logged(engine.tick(now: t0 + 3100)) // the last 600 s of focus end at 3000
        XCTAssertEqual(record?.seconds, 1500)
        XCTAssertEqual(record?.spans, [span(0, 600), span(1800, 300), span(2400, 600)])
        XCTAssertEqual(record?.pausedSeconds, 1500)
        XCTAssertEqual(engine.focusSpans(at: t0 + 3100), [span(3000, 100)]) // the break started on time
    }

    func testStoppingWhilePausedDoesNotCountThePause() {
        let engine = startedEngine()
        engine.pause(reason: .user, now: t0 + 600)
        XCTAssertEqual(logged(engine.stop(now: t0 + 5000)), WorkRecord(start: t0, seconds: 600, completed: false))
        XCTAssertEqual(engine.focusSpans(at: t0 + 5000), [])
    }

    func testIdleTimeComesOffTheEndOfTheFocusBeforeIt() {
        let engine = startedEngine()
        engine.pause(reason: .idle, now: t0 + 600)
        engine.rewind(seconds: 60)
        engine.resume(now: t0 + 900)
        let record = logged(engine.stop(now: t0 + 1000))
        XCTAssertEqual(record?.seconds, 640)
        XCTAssertEqual(record?.spans, [span(0, 540), span(900, 100)])
    }

    func testRewindCanSpanSeveralStretches() {
        let engine = startedEngine()
        engine.pause(reason: .user, now: t0 + 100)
        engine.resume(now: t0 + 200)
        engine.pause(reason: .idle, now: t0 + 230)
        engine.rewind(seconds: 50)
        XCTAssertEqual(engine.focusSpans(at: t0 + 300), [span(0, 80)])
        engine.rewind(seconds: 5000)
        XCTAssertEqual(engine.focusSpans(at: t0 + 300), [])
        XCTAssertEqual(engine.remaining, 1500)
    }

    func testSpansAddUpToTheFocusTime() {
        let engine = startedEngine()
        var now = t0
        var record: WorkRecord?
        for minute in 1...40 where record == nil {
            now += 60
            record = logged(engine.pause(reason: .user, now: now))
            now += Double(minute * 7)
            engine.resume(now: now)
        }
        XCTAssertEqual(record?.spans?.reduce(0) { $0 + $1.seconds }, 1500)
        XCTAssertEqual(record?.spans?.count, 25)
    }

    func testTrimmingPendingWorkShortensTheLastSpan() {
        let record = WorkRecord(start: t0, seconds: 900, completed: true, label: "A", spans: [span(0, 600), span(1200, 300)])
        let resolved = PendingWork(record: record, phaseEnd: t0 + 1500).resolve(now: t0 + 1520, idleSeconds: 60, threshold: 60)
        XCTAssertEqual(resolved, WorkRecord(start: t0, seconds: 860, completed: true, label: "A", spans: [span(0, 600), span(1200, 260)]))
        XCTAssertEqual(record.trimmed(to: 500).spans, [span(0, 500)])
    }

    func testRelabellingKeepsPauses() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let spans = [span(0, 600), span(1200, 300)]
        let store = StatsStore(fileURL: url)
        try store.append(WorkRecord(start: t0, seconds: 900, completed: true, spans: spans))
        try store.setLabel("Thesis", at: 0)
        XCTAssertEqual(StatsStore(fileURL: url).records, [WorkRecord(start: t0, seconds: 900, completed: true, label: "Thesis", spans: spans)])
    }

    func testTimelineShowsPausesAndTheRealEnd() {
        let record = WorkRecord(start: t0, seconds: 5400, completed: true, spans: [span(0, 1800), span(3600, 3600)])
        let block = DayLog.week(records: [record], now: t0 + 9000, calendar: calendar).last?.blocks.first
        XCTAssertEqual(block?.pieces, [DayLog.Piece(start: 8, end: 8.5), DayLog.Piece(start: 9, end: 10)])
        XCTAssertEqual(block?.end, 10)
    }

    func testFocusAfterMidnightIsLeftOffTheTimeline() {
        let late = t0 + 15.5 * 3600 // 23:30
        let spans = [FocusSpan(start: late, seconds: 600), FocusSpan(start: late + 1500, seconds: 600), FocusSpan(start: late + 3600, seconds: 60)]
        let pieces = DayLog.pieces(of: spans, calendar: calendar)
        XCTAssertEqual(pieces.count, 2)
        XCTAssertEqual(pieces.last?.end, 24)
    }
}
