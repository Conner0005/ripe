import XCTest
@testable import PomodoroCore

final class SettingsStoreTests: XCTestCase {
    private let suite = "SettingsStoreTests"
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    func testLoadReturnsDefaultsWhenEmpty() {
        let settings = SettingsStore(defaults: defaults).load()
        XCTAssertEqual(settings, PomodoroSettings())
        XCTAssertEqual(settings.workMinutes, 25)
        XCTAssertEqual(settings.breakMinutes, 5)
        XCTAssertEqual(settings.repeats, 4)
        XCTAssertFalse(settings.autoPauseEnabled)
    }

    func testSaveThenLoadRoundTrips() {
        var settings = PomodoroSettings()
        settings.workMinutes = 50
        settings.autoPauseEnabled = true
        settings.soundName = "Ping"
        SettingsStore(defaults: defaults).save(settings)
        XCTAssertEqual(SettingsStore(defaults: defaults).load(), settings)
    }

    func testCorruptDataFallsBackToDefaults() {
        defaults.set(Data("not json".utf8), forKey: SettingsStore.key)
        XCTAssertEqual(SettingsStore(defaults: defaults).load(), PomodoroSettings())
    }

    func testMissingKeysUseDefaults() {
        defaults.set(Data(#"{"workMinutes":40}"#.utf8), forKey: SettingsStore.key)
        let settings = SettingsStore(defaults: defaults).load()
        XCTAssertEqual(settings.workMinutes, 40)
        XCTAssertEqual(settings.breakMinutes, 5)
        XCTAssertTrue(settings.notificationsEnabled)
    }

    func testClampsOutOfRangeValues() {
        var settings = PomodoroSettings()
        settings.workMinutes = 0
        settings.repeats = 99
        settings.idleThresholdSeconds = 1
        settings.soundName = "NoSuchSound"
        let clamped = settings.clamped()
        XCTAssertEqual(clamped.workMinutes, 1)
        XCTAssertEqual(clamped.repeats, 12)
        XCTAssertEqual(clamped.idleThresholdSeconds, 15)
        XCTAssertEqual(clamped.soundName, "Glass")
    }

    func testAppTrackingDefaultsOnWhenMissing() {
        defaults.set(Data(#"{"workMinutes":40}"#.utf8), forKey: SettingsStore.key)
        XCTAssertTrue(SettingsStore(defaults: defaults).load().appTrackingEnabled)
    }

    func testShareHiddenAppsDefaultsEmptyWhenMissing() {
        defaults.set(Data(#"{"workMinutes":40}"#.utf8), forKey: SettingsStore.key)
        XCTAssertEqual(SettingsStore(defaults: defaults).load().shareHiddenApps, [])
    }

    func testShareHiddenAppsRoundTrips() {
        var settings = PomodoroSettings()
        settings.shareHiddenApps = ["Slack"]
        let store = SettingsStore(defaults: defaults)
        store.save(settings)
        XCTAssertEqual(store.load().shareHiddenApps, ["Slack"])
    }

    func testAppearanceFollowsTheMacByDefaultAndRoundTrips() {
        let store = SettingsStore(defaults: defaults)
        defaults.set(Data(#"{"workMinutes":40}"#.utf8), forKey: SettingsStore.key)
        var settings = store.load()
        XCTAssertEqual(settings.appearance, .system)
        settings.appearance = .light
        store.save(settings)
        XCTAssertEqual(store.load().appearance, .light)
    }

    func testWorkingHoursDefaultToNineToSixAndRoundTrip() {
        let store = SettingsStore(defaults: defaults)
        defaults.set(Data(#"{"workMinutes":40}"#.utf8), forKey: SettingsStore.key)
        var settings = store.load()
        XCTAssertEqual(settings.workingHours, 9...18)
        settings.setDayStart(7)
        settings.setDayEnd(15)
        store.save(settings)
        XCTAssertEqual(store.load().workingHours, 7...15)
    }

    func testWorkingHoursAlwaysEndAfterTheyStart() {
        var settings = PomodoroSettings()
        settings.setDayStart(12)
        XCTAssertEqual(settings.workingHours, 12...18)
        settings.setDayStart(18) // past the end: the end moves along with it
        XCTAssertEqual(settings.workingHours, 18...24)
        settings.setDayEnd(3)
        XCTAssertEqual(settings.workingHours, 18...19)
        settings.setDayStart(23)
        XCTAssertEqual(settings.workingHours, 23...24)
    }

    func testBrokenWorkingHoursFallBackToTheDefault() {
        for json in [#"{"dayStart":18,"dayEnd":9}"#, #"{"dayStart":-4,"dayEnd":9}"#, #"{"dayStart":99,"dayEnd":100}"#] {
            defaults.set(Data(json.utf8), forKey: SettingsStore.key)
            XCTAssertEqual(SettingsStore(defaults: defaults).load().workingHours, 9...18, json)
        }
    }

    func testDeskTomatoIsOnByDefaultAndRoundTrips() {
        let store = SettingsStore(defaults: defaults)
        defaults.set(Data(#"{"workMinutes":40,"deskTomatoSize":"gigantic"}"#.utf8), forKey: SettingsStore.key)
        var settings = store.load()
        XCTAssertTrue(settings.deskTomatoEnabled)
        XCTAssertEqual(settings.deskTomatoSize, .medium)
        XCTAssertEqual(settings.workMinutes, 40)
        settings.deskTomatoEnabled = false
        settings.deskTomatoSize = .large
        store.save(settings)
        XCTAssertFalse(store.load().deskTomatoEnabled)
        XCTAssertEqual(store.load().deskTomatoSize, .large)
    }

    func testPopIsOnByDefaultAndCanBeTurnedOff() {
        let store = SettingsStore(defaults: defaults)
        defaults.set(Data(#"{"workMinutes":40}"#.utf8), forKey: SettingsStore.key)
        var settings = store.load()
        XCTAssertTrue(settings.popEnabled)
        settings.popEnabled = false
        store.save(settings)
        XCTAssertFalse(store.load().popEnabled)
    }

    func testUnknownAppearanceKeepsOtherSettings() {
        defaults.set(Data(#"{"workMinutes":40,"appearance":"sepia"}"#.utf8), forKey: SettingsStore.key)
        let settings = SettingsStore(defaults: defaults).load()
        XCTAssertEqual(settings.appearance, .system)
        XCTAssertEqual(settings.workMinutes, 40)
    }

    func testDoubleTapOptionDefaultsOffWhenMissing() {
        defaults.set(Data(#"{"workMinutes":40}"#.utf8), forKey: SettingsStore.key)
        XCTAssertFalse(SettingsStore(defaults: defaults).load().doubleTapOptionEnabled)
    }
}
