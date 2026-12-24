import Foundation

public struct PomodoroSettings: Codable, Equatable {
    public var workMinutes = 25
    public var breakMinutes = 5
    public var repeats = 4
    public var soundEnabled = true
    public var soundName = "Glass"
    public var notificationsEnabled = true
    public var autoPauseEnabled = false
    public var idleThresholdSeconds = 60
    public var longBreakEnabled = false
    public var longBreakMinutes = 15
    public var longBreakEvery = 4
    public var hotkeyEnabled = true
    /// Double-tapping ⌥ Option starts/pauses; off by default because it needs Input Monitoring permission.
    public var doubleTapOptionEnabled = false
    public var appTrackingEnabled = true
    /// Apps the user unticked for the share card; empty means every top app is shown.
    public var shareHiddenApps: Set<String> = []
    public var goalEnabled = true
    /// Oldest first; change it with `setGoal`.
    public private(set) var goalRules: [GoalRule] = [.initial]
    /// In the order they were added; change them with `addLabel` and `removeLabel`.
    public private(set) var labels: [String] = []
    /// Attached to each work record as it's logged.
    public var currentLabel: String?

    public static let workRange = 1...180
    public static let breakRange = 1...60
    public static let repeatsRange = 1...12
    public static let idleThresholdRange = 15...600
    public static let longBreakRange = 1...60
    public static let longBreakEveryRange = 2...12
    public static let goalRange = 1...24
    public static let labelMaxLength = 30
    public static let soundNames = [
        "Basso", "Blow", "Bottle", "Frog", "Funk", "Glass", "Hero",
        "Morse", "Ping", "Pop", "Purr", "Sosumi", "Submarine", "Tink",
    ]

    public init() {}

    // Decode key-by-key so data saved by an older version (missing keys) keeps the values it has.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = PomodoroSettings()
        workMinutes = try container.decodeIfPresent(Int.self, forKey: .workMinutes) ?? fallback.workMinutes
        breakMinutes = try container.decodeIfPresent(Int.self, forKey: .breakMinutes) ?? fallback.breakMinutes
        repeats = try container.decodeIfPresent(Int.self, forKey: .repeats) ?? fallback.repeats
        soundEnabled = try container.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? fallback.soundEnabled
        soundName = try container.decodeIfPresent(String.self, forKey: .soundName) ?? fallback.soundName
        notificationsEnabled = try container.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? fallback.notificationsEnabled
        autoPauseEnabled = try container.decodeIfPresent(Bool.self, forKey: .autoPauseEnabled) ?? fallback.autoPauseEnabled
        idleThresholdSeconds = try container.decodeIfPresent(Int.self, forKey: .idleThresholdSeconds) ?? fallback.idleThresholdSeconds
        longBreakEnabled = try container.decodeIfPresent(Bool.self, forKey: .longBreakEnabled) ?? fallback.longBreakEnabled
        longBreakMinutes = try container.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? fallback.longBreakMinutes
        longBreakEvery = try container.decodeIfPresent(Int.self, forKey: .longBreakEvery) ?? fallback.longBreakEvery
        hotkeyEnabled = try container.decodeIfPresent(Bool.self, forKey: .hotkeyEnabled) ?? fallback.hotkeyEnabled
        doubleTapOptionEnabled = try container.decodeIfPresent(Bool.self, forKey: .doubleTapOptionEnabled) ?? fallback.doubleTapOptionEnabled
        appTrackingEnabled = try container.decodeIfPresent(Bool.self, forKey: .appTrackingEnabled) ?? fallback.appTrackingEnabled
        shareHiddenApps = try container.decodeIfPresent(Set<String>.self, forKey: .shareHiddenApps) ?? fallback.shareHiddenApps
        goalEnabled = try container.decodeIfPresent(Bool.self, forKey: .goalEnabled) ?? fallback.goalEnabled
        goalRules = try container.decodeIfPresent([GoalRule].self, forKey: .goalRules) ?? fallback.goalRules
        labels = try container.decodeIfPresent([String].self, forKey: .labels) ?? fallback.labels
        currentLabel = try container.decodeIfPresent(String.self, forKey: .currentLabel)
    }

    public var goal: GoalRule { goalRules.last ?? .initial }

    /// Takes effect from today; earlier days keep the goal they had. Ignored if no weekday is left.
    public mutating func setGoal(sessions: Int, weekdays: Set<Int>, now: Date, calendar: Calendar = .current) {
        guard !weekdays.isEmpty else { return }
        goalRules.removeAll { calendar.isDate($0.from, inSameDayAs: now) }
        goalRules.append(GoalRule(from: now, sessions: Self.clamp(sessions, to: Self.goalRange), weekdays: weekdays))
    }

    /// Adds a label and selects it. A name that already exists (ignoring case) is just selected.
    public mutating func addLabel(_ name: String) {
        let words = name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let label = String(words.prefix(Self.labelMaxLength)).trimmingCharacters(in: .whitespaces)
        guard !label.isEmpty else { return }
        if let existing = labels.first(where: { $0.caseInsensitiveCompare(label) == .orderedSame }) {
            currentLabel = existing
        } else {
            labels.append(label)
            currentLabel = label
        }
    }

    /// Takes the label off the list. Time already logged under it is kept.
    public mutating func removeLabel(_ label: String) {
        labels.removeAll { $0 == label }
        if currentLabel == label { currentLabel = nil }
    }

    public func clamped() -> PomodoroSettings {
        var settings = self
        settings.workMinutes = Self.clamp(workMinutes, to: Self.workRange)
        settings.breakMinutes = Self.clamp(breakMinutes, to: Self.breakRange)
        settings.repeats = Self.clamp(repeats, to: Self.repeatsRange)
        settings.idleThresholdSeconds = Self.clamp(idleThresholdSeconds, to: Self.idleThresholdRange)
        settings.longBreakMinutes = Self.clamp(longBreakMinutes, to: Self.longBreakRange)
        settings.longBreakEvery = Self.clamp(longBreakEvery, to: Self.longBreakEveryRange)
        if !Self.soundNames.contains(soundName) {
            settings.soundName = PomodoroSettings().soundName
        }
        if goalRules.isEmpty { settings.goalRules = [.initial] }
        if let label = currentLabel, !labels.contains(label) { settings.currentLabel = nil }
        return settings
    }

    private static func clamp(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
