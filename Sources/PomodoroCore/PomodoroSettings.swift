import Foundation

/// Light or dark for Ripe's windows, whatever the Mac is set to.
public enum AppearanceMode: String, Codable, CaseIterable {
    case system, light, dark
}

public enum DeskTomatoSize: String, Codable, CaseIterable {
    case small, medium, large

    /// Side of the square it's drawn in.
    public var points: Double {
        switch self {
        case .small: 80
        case .medium: 112
        case .large: 156
        }
    }
}

public struct PomodoroSettings: Codable, Equatable {
    public var workMinutes = 25
    public var breakMinutes = 5
    public var repeats = 4
    public var soundEnabled = true
    public var soundName = "Glass"
    public var notificationsEnabled = true
    /// The tomato that pops under the menu bar when a focus session ends.
    public var popEnabled = true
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
    public var appearance = AppearanceMode.system
    /// The tomato that sits on screen; switched in the menu bar window.
    public var deskTomatoEnabled = true
    public var deskTomatoSize = DeskTomatoSize.medium
    /// Working hours, 0 to 24, that the timelines show. Change them with `setDayStart` and `setDayEnd`.
    public private(set) var dayStart = 9
    public private(set) var dayEnd = 18
    public var goalEnabled = true
    /// Oldest first; change it with `setGoal`.
    public private(set) var goalRules: [GoalRule] = [.initial]
    /// In the order they were added; change them with `addLabel` and `removeLabel`.
    public private(set) var labels: [String] = []
    /// Position in `LabelColor.palette` for each label. Removed labels keep theirs, so past sessions stay coloured.
    public private(set) var labelColors: [String: Int] = [:]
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
        popEnabled = try container.decodeIfPresent(Bool.self, forKey: .popEnabled) ?? fallback.popEnabled
        autoPauseEnabled = try container.decodeIfPresent(Bool.self, forKey: .autoPauseEnabled) ?? fallback.autoPauseEnabled
        idleThresholdSeconds = try container.decodeIfPresent(Int.self, forKey: .idleThresholdSeconds) ?? fallback.idleThresholdSeconds
        longBreakEnabled = try container.decodeIfPresent(Bool.self, forKey: .longBreakEnabled) ?? fallback.longBreakEnabled
        longBreakMinutes = try container.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? fallback.longBreakMinutes
        longBreakEvery = try container.decodeIfPresent(Int.self, forKey: .longBreakEvery) ?? fallback.longBreakEvery
        hotkeyEnabled = try container.decodeIfPresent(Bool.self, forKey: .hotkeyEnabled) ?? fallback.hotkeyEnabled
        doubleTapOptionEnabled = try container.decodeIfPresent(Bool.self, forKey: .doubleTapOptionEnabled) ?? fallback.doubleTapOptionEnabled
        appTrackingEnabled = try container.decodeIfPresent(Bool.self, forKey: .appTrackingEnabled) ?? fallback.appTrackingEnabled
        shareHiddenApps = try container.decodeIfPresent(Set<String>.self, forKey: .shareHiddenApps) ?? fallback.shareHiddenApps
        // An unknown mode, e.g. from a newer version, must not throw away every other setting.
        deskTomatoEnabled = try container.decodeIfPresent(Bool.self, forKey: .deskTomatoEnabled) ?? fallback.deskTomatoEnabled
        deskTomatoSize = (try? container.decodeIfPresent(DeskTomatoSize.self, forKey: .deskTomatoSize)) ?? fallback.deskTomatoSize
        appearance = (try? container.decodeIfPresent(AppearanceMode.self, forKey: .appearance)) ?? fallback.appearance
        dayStart = try container.decodeIfPresent(Int.self, forKey: .dayStart) ?? fallback.dayStart
        dayEnd = try container.decodeIfPresent(Int.self, forKey: .dayEnd) ?? fallback.dayEnd
        goalEnabled = try container.decodeIfPresent(Bool.self, forKey: .goalEnabled) ?? fallback.goalEnabled
        goalRules = try container.decodeIfPresent([GoalRule].self, forKey: .goalRules) ?? fallback.goalRules
        labels = try container.decodeIfPresent([String].self, forKey: .labels) ?? fallback.labels
        labelColors = try container.decodeIfPresent([String: Int].self, forKey: .labelColors) ?? fallback.labelColors
        currentLabel = try container.decodeIfPresent(String.self, forKey: .currentLabel)
    }

    public var workingHours: ClosedRange<Int> { dayStart...max(dayEnd, dayStart) }

    /// Moving the start past the end moves the end too, keeping the same number of hours where the day allows.
    public mutating func setDayStart(_ hour: Int) {
        let length = dayEnd - dayStart
        dayStart = Self.clamp(hour, to: 0...23)
        if dayEnd <= dayStart { dayEnd = min(dayStart + length, 24) }
    }

    /// Always at least an hour after the start.
    public mutating func setDayEnd(_ hour: Int) {
        dayEnd = Self.clamp(hour, to: (dayStart + 1)...24)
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
            assignColor(to: label)
            currentLabel = label
        }
    }

    public func color(for label: String?) -> LabelColor {
        guard let label, let index = labelColors[label], LabelColor.palette.indices.contains(index) else { return .none }
        return LabelColor.palette[index]
    }

    public mutating func setColor(_ index: Int, for label: String) {
        guard labels.contains(label), LabelColor.palette.indices.contains(index) else { return }
        labelColors[label] = index
    }

    /// Gives a label the first of the colours that the fewest listed labels use, unless it already has one.
    private mutating func assignColor(to label: String) {
        if let index = labelColors[label], LabelColor.palette.indices.contains(index) { return }
        let used = labels.filter { $0 != label }.compactMap { labelColors[$0] }
        labelColors[label] = LabelColor.palette.indices.min { a, b in
            used.filter { $0 == a }.count < used.filter { $0 == b }.count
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
        if !(0...23).contains(dayStart) || !((dayStart + 1)...24).contains(dayEnd) {
            settings.dayStart = PomodoroSettings().dayStart
            settings.dayEnd = PomodoroSettings().dayEnd
        }
        if goalRules.isEmpty { settings.goalRules = [.initial] }
        for label in labels { settings.assignColor(to: label) } // labels from before colours existed
        if let label = currentLabel, !labels.contains(label) { settings.currentLabel = nil }
        return settings
    }

    private static func clamp(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
