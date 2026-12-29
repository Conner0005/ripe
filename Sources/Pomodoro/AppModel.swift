import Accessibility
import AppKit
import PomodoroCore
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var settings: PomodoroSettings {
        didSet {
            settingsStore.save(settings)
            applyShortcuts()
            if settings.goalRules != oldValue.goalRules { refreshSummary() }
            if settings.deskTomatoEnabled != oldValue.deskTomatoEnabled || settings.deskTomatoSize != oldValue.deskTomatoSize {
                deskTomato.update()
            }
        }
    }
    @Published private(set) var status: EngineStatus = .idle
    @Published private(set) var phase: Phase?
    @Published private(set) var remaining: TimeInterval = 0
    @Published private(set) var totalCycles = 0
    @Published private(set) var summary: StatsSummary
    @Published private(set) var goal: GoalProgress
    /// The last 7 days of sessions; the last entry is today.
    @Published private(set) var week: [DayLog]
    @Published private(set) var phaseStart: Date?
    /// Double-tap ⌥ is on but Input Monitoring hasn't been allowed yet.
    @Published private(set) var doubleTapNeedsPermission = false

    private let engine = TimerEngine()
    private let settingsStore: SettingsStore
    private let statsStore: StatsStore
    private let notifier = Notifier()
    private var ticker: Timer?
    private var activity: NSObjectProtocol?
    private var sleepObserver: NSObjectProtocol?
    private var dayObservers: [NSObjectProtocol] = []
    private var sequenceWorkedSeconds = 0
    private var pendingWork: PendingWork?
    private var appTally = AppTally()
    private lazy var hotKey = HotKey { [weak self] in
        MainActor.assumeIsolated { self?.togglePauseFromShortcut() }
    }
    private lazy var optionDoubleTap = OptionDoubleTap { [weak self] in
        MainActor.assumeIsolated { self?.togglePauseFromShortcut() }
    }
    private var askedForInputMonitoring = false
    private lazy var deskTomato = DeskTomato(model: self)

    init() {
        let settingsStore = SettingsStore()
        let statsURL = (try? StatsStore.defaultURL())
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("pomodoro-stats.json")
        let statsStore = StatsStore(fileURL: statsURL)
        self.settingsStore = settingsStore
        self.statsStore = statsStore
        let settings = settingsStore.load()
        self.settings = settings
        self.summary = StatsSummary(records: statsStore.records, now: Date())
        self.goal = GoalProgress(records: statsStore.records, rules: settings.goalRules, now: Date())
        self.week = DayLog.week(records: statsStore.records, now: Date())

        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.pause(reason: .sleep) }
        }
        watchForNewDay()
        notifier.requestAuthorization()
        applyShortcuts()
        DispatchQueue.main.async { [weak self] in // once the app has finished starting
            MainActor.assumeIsolated { self?.deskTomato.update() }
        }
    }

    func togglePause() {
        switch status {
        case .idle: start()
        case .running: pause(reason: .user)
        case .paused:
            engine.resume(now: Date())
            sync()
        }
    }

    /// Shows a sign as well, because the menu bar window usually isn't open to confirm it.
    private func togglePauseFromShortcut() {
        togglePause()
        // Not over the tomato (the session ended at that very moment) or the menu bar window, which shows it already.
        let isMenuOpen = NSApp.windows.contains { $0.isVisible && String(describing: type(of: $0)).contains("MenuBarExtra") }
        guard status != .idle, !Overlay.pop.isShowing, !isMenuOpen else { return }
        let isRunning = status == .running
        let title = isRunning ? (phase?.kind == .rest ? "Break" : "Focus") : "Paused"
        let sign = ShortcutSign(symbol: isRunning ? "play.fill" : "pause.fill", title: title, time: TimeFormat.clock(remaining))
        Overlay.sign.show(size: ShortcutSign.size, seconds: ShortcutSign.seconds, coversMenuBar: false) { _ in
            sign.windowAppearance(settings.appearance)
        }
        AccessibilityNotification.Announcement(title).post()
    }

    func skip() {
        handle(engine.skip(now: Date()))
        sync()
    }

    func stop() {
        handle(engine.stop(now: Date()))
        commitPendingWork()
        stopTicker()
        sync()
    }

    /// "Today" has to roll over by itself, even if Ripe is left idle for days. Midnight is announced by the system;
    /// waking, clock changes and opening a window are checked too, in case the Mac was asleep or travelling.
    private func watchForNewDay() {
        let refresh: @Sendable (Notification) -> Void = { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshIfDayChanged() }
        }
        let names: [Notification.Name] = [.NSCalendarDayChanged, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange,
                                          NSWindow.didBecomeKeyNotification]
        dayObservers = names.map {
            NotificationCenter.default.addObserver(forName: $0, object: nil, queue: .main, using: refresh)
        }
        dayObservers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: refresh
        ))
    }

    private func refreshIfDayChanged() {
        if week.last?.isToday(now: Date()) != true { refreshSummary() }
    }

    func refreshSummary() {
        summary = StatsSummary(records: statsStore.records, now: Date())
        goal = GoalProgress(records: statsStore.records, rules: settings.goalRules, now: Date())
        week = DayLog.week(records: statsStore.records, now: Date())
    }

    var records: [WorkRecord] { statsStore.records }

    /// The focus session in progress, for today's timeline; nil during breaks and when idle.
    var session: RunningSession? {
        guard let phase, phase.kind == .work, phase.duration > 0,
              let phaseStart, Calendar.current.isDateInToday(phaseStart) else { return nil }
        let now = Date()
        let start = DayLog.hour(of: phaseStart)
        // If it carries on from now without another pause. While paused, this moves later as time passes.
        let end = start + (now.timeIntervalSince(phaseStart) + remaining) / 3600
        return RunningSession(start: start, end: min(end, 24),
                              pieces: DayLog.pieces(of: engine.focusSpans(at: now)), label: settings.currentLabel)
    }

    /// Changes the label of a saved session; `record` is its position in `records`.
    func setLabel(_ label: String?, forRecord record: Int) {
        do {
            try statsStore.setLabel(label, at: record)
        } catch {
            NSAlert(error: error).runModal()
        }
        refreshSummary()
    }

    /// Asks first, because a deleted session can't be brought back.
    func delete(_ record: WorkRecord) {
        let when = record.start.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute())
        let units: Set<Duration.UnitsFormatStyle.Unit> = record.seconds < 60 ? [.seconds] : [.hours, .minutes]
        let length = Duration.seconds(record.seconds).formatted(.units(allowed: units, width: .wide, fractionalPart: .hide(rounded: .down)))
        // Sessions ended early never counted towards the streak.
        let countsInStreak = record.completed && settings.goalEnabled
        let alert = NSAlert()
        alert.messageText = "Delete this session?"
        alert.informativeText = """
            \([record.label, when, length].compactMap { $0 }.joined(separator: ", "))

            It comes off your totals\(countsInStreak ? ", streak" : "") and share cards. You can’t undo this.
            """
        let button = alert.addButton(withTitle: "Delete")
        button.hasDestructiveAction = true
        button.keyEquivalent = "" // so pressing Return can’t delete it by accident
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true) // or it could open behind another app
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try statsStore.delete(record)
        } catch {
            NSAlert(error: error).runModal()
        }
        refreshSummary()
    }

    /// Plays the break-time animation; `next` is nil after the last session.
    func showPop(next: Phase?) {
        var title = "All done!", subtitle = "That was your last session"
        if let next {
            let minutes = Int(next.duration / 60)
            title = "Break time!"
            subtitle = "\(minutes) \(minutes == 1 ? "minute" : "minutes"), off you go"
        }
        if deskTomato.pop(title: title, subtitle: subtitle) { return }
        // A little longer than the animation, which only starts once the window is on screen.
        Overlay.pop.show(size: PopView.size, seconds: PopFrame.duration + 0.3, coversMenuBar: true) { icon in
            PopView(title: title, subtitle: subtitle, start: .menuBar(icon: icon))
                .windowAppearance(settings.appearance)
        }
    }

    /// Tries double-tap ⌥ again, e.g. after the user allowed Input Monitoring.
    func retryDoubleTap() {
        applyShortcuts()
    }

    private func applyShortcuts() {
        if settings.hotkeyEnabled { hotKey.register() } else { hotKey.unregister() }
        if settings.doubleTapOptionEnabled {
            doubleTapNeedsPermission = !optionDoubleTap.start()
            if doubleTapNeedsPermission && !askedForInputMonitoring {
                askedForInputMonitoring = true
                OptionDoubleTap.requestPermission()
            }
        } else {
            optionDoubleTap.stop()
            doubleTapNeedsPermission = false
        }
    }

    private func start() {
        commitPendingWork()
        sequenceWorkedSeconds = 0
        appTally = AppTally()
        engine.start(settings: settings, now: Date())
        startTicker()
        refreshSummary()
        sync()
    }

    private func pause(reason: PauseReason) {
        handle(engine.pause(reason: reason, now: Date()))
        sync()
    }

    // Keeps running while paused so an idle pause can auto-resume.
    private func startTicker() {
        stopTicker()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common) // .common keeps ticking while the menu is open
        ticker = timer
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "Ripe timer running"
        )
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
    }

    private func tick() {
        let now = Date()
        sampleFrontApp()
        handle(engine.tick(now: now))
        let idleSeconds = IdleDetector.secondsSinceLastInput()
        let threshold = TimeInterval(settings.idleThresholdSeconds)
        if let pending = pendingWork,
           let record = pending.resolve(now: now, idleSeconds: idleSeconds, threshold: threshold) {
            pendingWork = nil
            save(record)
        }
        let action = AutoPausePolicy.decide(
            enabled: settings.autoPauseEnabled,
            status: engine.status,
            phaseKind: engine.currentPhase?.kind,
            idleSeconds: idleSeconds,
            threshold: threshold
        )
        switch action {
        case .pause(let rewind):
            handle(engine.pause(reason: .idle, now: now))
            engine.rewind(seconds: rewind)
        case .resume:
            engine.resume(now: now)
        case .none:
            break
        }
        if engine.status == .idle && pendingWork == nil {
            stopTicker()
        }
        sync()
    }

    /// One second of focus for whichever app is in front. Ripe's own windows (Statistics, Settings) don't count.
    private func sampleFrontApp() {
        guard settings.appTrackingEnabled, engine.status == .running, engine.currentPhase?.kind == .work else { return }
        let front = NSWorkspace.shared.frontmostApplication
        if front == NSRunningApplication.current { return }
        appTally.add(front?.localizedName)
    }

    private func handle(_ events: [EngineEvent]) {
        for event in events {
            switch event {
            case .workLogged(let logged):
                let apps = settings.appTrackingEnabled ? appTally.scaled(to: logged.seconds) : nil
                let record = logged.with(apps: apps, label: settings.currentLabel)
                appTally = AppTally()
                sequenceWorkedSeconds += record.seconds
                commitPendingWork()
                // Idle as the phase ends: hold the record so the idle tail can be trimmed if the user is away.
                if record.completed, settings.autoPauseEnabled,
                   IdleDetector.secondsSinceLastInput() >= AutoPausePolicy.activityWindow {
                    pendingWork = PendingWork(record: record, phaseEnd: Date())
                } else {
                    save(record)
                }
            case .phaseCompleted(let phase, let next):
                if phase.kind == .work, settings.popEnabled { showPop(next: next) }
                // The last phase is announced by .finished instead.
                if let next {
                    notifier.announce(
                        PhaseMessages.completed(phase, next: next, totalCycles: engine.totalCycles),
                        settings: settings
                    )
                }
            case .finished:
                notifier.announce(PhaseMessages.finished(workedSeconds: sequenceWorkedSeconds), settings: settings)
                if pendingWork == nil { stopTicker() } // otherwise tick() stops it once the pending record resolves
            }
        }
    }

    private func save(_ record: WorkRecord) {
        guard record.seconds >= 1 else { return }
        do {
            try statsStore.append(record)
        } catch {
            NSLog("Ripe: failed to save stats: \(error)")
        }
        refreshSummary()
    }

    private func commitPendingWork() {
        if let pendingWork { save(pendingWork.record) }
        pendingWork = nil
    }

    private func sync() {
        status = engine.status
        phase = engine.currentPhase
        phaseStart = engine.currentPhaseStart
        remaining = engine.remaining
        totalCycles = engine.totalCycles
    }
}
