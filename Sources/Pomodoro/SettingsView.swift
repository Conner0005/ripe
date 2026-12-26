import AppKit
import PomodoroCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State private var launchAtLogin = LoginItem.isEnabled
    @State private var loginError: String?

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Appearance", selection: $model.settings.appearance) {
                    Text("System").tag(AppearanceMode.system)
                    Text("Light").tag(AppearanceMode.light)
                    Text("Dark").tag(AppearanceMode.dark)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Picker("Tomato on screen", selection: $model.settings.deskTomatoSize) {
                    ForEach(DeskTomatoSize.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
                .pickerStyle(.segmented)
                if !model.settings.deskTomatoEnabled {
                    Text("It's hidden at the moment. Show it from the menu bar window.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Section("Timer") {
                NumberRow(title: "Work", unit: "min", value: $model.settings.workMinutes, range: PomodoroSettings.workRange)
                NumberRow(title: "Break", unit: "min", value: $model.settings.breakMinutes, range: PomodoroSettings.breakRange)
                NumberRow(title: "Repeats", unit: "sessions", value: $model.settings.repeats, range: PomodoroSettings.repeatsRange)
                if model.status != .idle {
                    Text("Changes apply the next time you start.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Section("Long break") {
                Toggle("Take a long break", isOn: $model.settings.longBreakEnabled)
                NumberRow(title: "Long break", unit: "min",
                          value: $model.settings.longBreakMinutes, range: PomodoroSettings.longBreakRange)
                    .disabled(!model.settings.longBreakEnabled)
                NumberRow(title: "After every", unit: "sessions",
                          value: $model.settings.longBreakEvery, range: PomodoroSettings.longBreakEveryRange)
                    .disabled(!model.settings.longBreakEnabled)
                if model.settings.longBreakEnabled && model.settings.repeats <= model.settings.longBreakEvery {
                    Text("No long break will happen: Repeats must be more than \(model.settings.longBreakEvery).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Section("Working hours") {
                Picker("From", selection: Binding(get: { model.settings.dayStart }, set: { model.settings.setDayStart($0) })) {
                    ForEach(0..<24, id: \.self) { Text(TimeFormat.hour($0)).tag($0) }
                }
                Picker("To", selection: Binding(get: { model.settings.dayEnd }, set: { model.settings.setDayEnd($0) })) {
                    ForEach(Array((model.settings.dayStart + 1)...24), id: \.self) { Text($0 == 24 ? "midnight" : TimeFormat.hour($0)).tag($0) }
                }
                Text("The hours your timelines show. They stretch to fit any session outside them.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Daily goal") {
                Toggle("Set a daily goal", isOn: $model.settings.goalEnabled)
                NumberRow(title: "Goal per day", unit: "sessions", value: goalSessions, range: PomodoroSettings.goalRange)
                    .disabled(!model.settings.goalEnabled)
                LabeledContent("Days") {
                    HStack(spacing: 4) {
                        ForEach(orderedWeekdays, id: \.self) { weekday in
                            Toggle(Calendar.current.shortWeekdaySymbols[weekday - 1], isOn: goalWeekday(weekday))
                                .toggleStyle(.button)
                                .controlSize(.small)
                        }
                    }
                }
                .disabled(!model.settings.goalEnabled)
                Text("Other days never break your streak. Changes apply from today; earlier days keep the goal they had.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Labels") {
                if model.settings.labels.isEmpty {
                    Text("Add labels from the menu bar window to see where your focus time goes.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.settings.labels, id: \.self) { label in
                        HStack {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color(model.settings.color(for: label)))
                                .frame(width: 14, height: 14)
                            Text(label).lineLimit(1)
                            Spacer()
                            Picker("Colour for \(label)", selection: labelColor(label)) {
                                ForEach(LabelColor.palette.indices, id: \.self) { Text(LabelColor.palette[$0].name).tag($0) }
                            }
                            .labelsHidden()
                            .fixedSize()
                            Button("Remove") { model.settings.removeLabel(label) }
                                .accessibilityLabel("Remove \(label)")
                        }
                    }
                    Text("Time already logged under a removed label stays in Statistics.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Section("Alerts") {
                Toggle("Play sound", isOn: $model.settings.soundEnabled)
                Picker("Sound", selection: $model.settings.soundName) {
                    ForEach(PomodoroSettings.soundNames, id: \.self) { Text($0).tag($0) }
                }
                .disabled(!model.settings.soundEnabled)
                .onChange(of: model.settings.soundName) { _, name in
                    AlertSound.play(name)
                }
                Toggle("Show notifications", isOn: $model.settings.notificationsEnabled)
                HStack {
                    Toggle("Pop a tomato when a session ends", isOn: $model.settings.popEnabled)
                    Button("Preview") {
                        model.showPop(next: Phase(kind: .rest, cycle: 1, duration: TimeInterval(model.settings.breakMinutes * 60)))
                    }
                }
            }
            Section("Auto-pause") {
                Toggle("Pause work when I'm idle", isOn: $model.settings.autoPauseEnabled)
                NumberRow(title: "Idle after", unit: "seconds", value: $model.settings.idleThresholdSeconds,
                          range: PomodoroSettings.idleThresholdRange, step: 15)
                    .disabled(!model.settings.autoPauseEnabled)
                Text("Pauses when there's no mouse or keyboard activity and resumes when you're back. Idle time isn't counted as work.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Insights") {
                Toggle("Track which app I'm focusing in", isOn: $model.settings.appTrackingEnabled)
                Text("Only app names and seconds, stored on this Mac. Shown in Statistics, where you choose which apps appear on the share card.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("General") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        do {
                            try LoginItem.setEnabled(enabled)
                            loginError = nil
                        } catch {
                            loginError = error.localizedDescription
                            launchAtLogin = LoginItem.isEnabled
                        }
                    }
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
                Toggle("Start/pause with ⌃⌥⌘P from any app", isOn: $model.settings.hotkeyEnabled)
                Toggle("Start/pause by double-tapping ⌥ Option", isOn: $model.settings.doubleTapOptionEnabled)
                if model.doubleTapNeedsPermission {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Allow Ripe under Input Monitoring in System Settings, then click Check Again. macOS may ask you to reopen Ripe.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack {
                            Button("Open Input Monitoring") {
                                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
                            }
                            Button("Check Again") { model.retryDoubleTap() }
                        }
                    }
                } else {
                    Text("Needs Input Monitoring permission. Ripe only watches for the ⌥ key and never records what you type.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        // A grouped Form scrolls, so it has no natural height; without one the window opens as a bare title bar.
        .frame(width: 400, height: 680)
        .windowAppearance(model.settings.appearance)
    }

    private func labelColor(_ label: String) -> Binding<Int> {
        Binding(
            get: { model.settings.labelColors[label] ?? 0 },
            set: { model.settings.setColor($0, for: label) }
        )
    }

    private var goal: GoalRule { model.settings.goal }

    private var goalSessions: Binding<Int> {
        Binding(
            get: { goal.sessions },
            set: { model.settings.setGoal(sessions: $0, weekdays: goal.weekdays, now: Date()) }
        )
    }

    /// Unticking the last day does nothing, so there's always a day to aim for.
    private func goalWeekday(_ weekday: Int) -> Binding<Bool> {
        Binding(
            get: { goal.weekdays.contains(weekday) },
            set: { isOn in
                let weekdays = isOn ? goal.weekdays.union([weekday]) : goal.weekdays.subtracting([weekday])
                model.settings.setGoal(sessions: goal.sessions, weekdays: weekdays, now: Date())
            }
        )
    }

    private var orderedWeekdays: [Int] {
        (0..<7).map { (Calendar.current.firstWeekday - 1 + $0) % 7 + 1 }
    }
}
