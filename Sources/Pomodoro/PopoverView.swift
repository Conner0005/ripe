import AppKit
import PomodoroCore
import SwiftUI

/// The panel shown when clicking the menu bar icon: the clock and controls over a timeline of today's sessions.
struct PopoverView: View {
    @ObservedObject var model: AppModel
    @State private var isAddingLabel = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    labelLine
                    HStack {
                        clock
                        Spacer(minLength: 8)
                        controls
                    }
                }
                timeline
                todayLine
                deskTomatoSwitch
            }
            .padding(16)
            Rectangle().fill(Theme.line).frame(height: 1)
            footer
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
        }
        .frame(width: 332)
        .foregroundStyle(Theme.ink)
        .background(Theme.window)
        .windowAppearance(model.settings.appearance)
        .onAppear { model.refreshSummary() } // keeps "today" correct after midnight
    }

    // MARK: Sections

    private var labelLine: some View {
        HStack(spacing: 7) {
            if !isAddingLabel {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(model.settings.color(for: model.settings.currentLabel)))
                    .frame(width: 10, height: 10)
            }
            LabelPicker(settings: $model.settings, isAdding: $isAddingLabel)
            if !isAddingLabel {
                Spacer(minLength: 8)
                if let phase = model.phase, phase.kind == .rest, phase.duration > 0 {
                    Image(nsImage: TomatoImage.image(for: .juice(Juice.step(progress: 1 - model.remaining / phase.duration))))
                        .resizable()
                        .frame(width: 20, height: 20)
                        .accessibilityHidden(true)
                }
                Text(phaseText).font(.callout).foregroundStyle(Theme.muted)
            }
        }
        .frame(minHeight: 22)
    }

    private var clock: some View {
        Text(TimeFormat.clock(timeLeft))
            .font(.system(size: 44, weight: .semibold, design: .monospaced))
            .tracking(-1.5)
            .lineLimit(1)
            .minimumScaleFactor(0.6) // sessions over an hour need more digits
            .foregroundStyle(isPaused ? Theme.muted : Theme.ink)
            .contentTransition(.numericText(countsDown: true))
    }

    private var controls: some View {
        HStack(spacing: 6) {
            controlButton(model.status == .running ? "pause.fill" : "play.fill", primaryTitle, width: 44, solid: true) {
                model.togglePause()
            }
            .help("\(primaryTitle) (Space)")
            .keyboardShortcut(isAddingLabel ? nil : KeyboardShortcut(.space, modifiers: [])) // Space types while naming a label
            Group {
                controlButton("forward.end.fill", "Skip phase", width: 34, solid: false) { model.skip() }
                    .help("Skip phase")
                controlButton("stop.fill", "Stop", width: 34, solid: false) { model.stop() }
                    .help("Stop")
            }
            .disabled(isIdle)
            .opacity(isIdle ? 0.4 : 1)
        }
    }

    private var timeline: some View {
        let blocks = model.week.last?.blocks ?? []
        let session = model.session
        let axis = HourAxis(blocks: blocks + [session?.block].compactMap { $0 }, hours: model.settings.workingHours)
        return VStack(spacing: 5) {
            TimelineTrack(blocks: blocks, session: session, axis: axis, settings: model.settings,
                          records: model.records, setLabel: { model.setLabel($0, forRecord: $1) }, delete: { model.delete($0) })
                .frame(height: 32)
                .padding(.vertical, 7)
                .background(Theme.track, in: RoundedRectangle(cornerRadius: 8))
            HourLabels(axis: axis)
        }
    }

    private var todayLine: some View {
        HStack(spacing: 4) {
            Text(todayCount).fontWeight(.semibold)
            Text("today · \(TimeFormat.duration(model.summary.todaySeconds))")
            Spacer()
            if model.settings.goalEnabled && model.goal.streak > 0 {
                Text("\(model.goal.streak)-day").fontWeight(.semibold)
                Text("streak")
            }
        }
        .monospacedDigit()
    }

    private var deskTomatoSwitch: some View {
        Toggle(isOn: $model.settings.deskTomatoEnabled) {
            HStack(spacing: 7) {
                Image(nsImage: TomatoImage.image(for: .idle))
                Text("Tomato on screen")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
        .tint(TomatoArt.red)
        .help("Click it to start or pause, drag it to move, right-click for its size")
    }

    private var footer: some View {
        HStack {
            footerButton("Statistics") {
                WindowPresenter.shared.show(id: "stats", title: "Statistics") { StatsView(model: model) }
            }
            Spacer()
            footerButton("Settings") {
                WindowPresenter.shared.show(id: "settings", title: "Settings") { SettingsView(model: model) }
            }
            .keyboardShortcut(",")
            Spacer()
            footerButton("Quit") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
    }

    // MARK: Building blocks

    private func controlButton(_ symbol: String, _ title: String, width: CGFloat, solid: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: solid ? 17 : 12, weight: .semibold))
                .foregroundStyle(solid ? Theme.window : Theme.ink)
                .frame(width: width, height: 44)
                .background(solid ? Theme.ink : Theme.button, in: RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func footerButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .foregroundStyle(Theme.muted)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Derived state

    private var isIdle: Bool { model.status == .idle }

    private var isPaused: Bool {
        if case .paused = model.status { return true }
        return false
    }

    private var timeLeft: TimeInterval {
        isIdle ? TimeInterval(model.settings.workMinutes * 60) : model.remaining
    }

    private var phaseText: String {
        switch model.status {
        case .idle: return "\(model.settings.repeats) × \(model.settings.workMinutes) min"
        case .paused(.user): return "Paused"
        case .paused(.idle): return "Paused, you're away"
        case .paused(.sleep): return "Paused, Mac slept"
        case .running:
            guard let phase = model.phase else { return "" }
            return "\(phase.kind == .work ? "Focus" : "Break") \(phase.cycle) of \(model.totalCycles)"
        }
    }

    private var primaryTitle: String {
        switch model.status {
        case .idle: return "Start"
        case .running: return "Pause"
        case .paused: return "Resume"
        }
    }

    /// Days off show a plain count, without a target to miss.
    private var todayCount: String {
        let sessions = model.summary.todaySessions
        if model.settings.goalEnabled && model.goal.isActiveToday { return "\(sessions) of \(model.goal.goal)" }
        return "\(sessions) \(sessions == 1 ? "session" : "sessions")"
    }
}
