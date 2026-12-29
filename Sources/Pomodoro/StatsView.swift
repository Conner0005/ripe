import AppKit
import PomodoroCore
import SwiftUI
import UniformTypeIdentifiers

/// The week as a log: one row per day, with each session placed at the time it happened.
struct StatsView: View {
    @ObservedObject var model: AppModel
    @State private var cardURL: URL?
    @State private var harvestURL: URL?
    @State private var cardsRendered = false
    @State private var stickerCopied = false
    @State private var showsApps = false
    /// 0 is the last 7 days, 1 the 7 days before that, and so on.
    @State private var weeksBack = 0

    private let dayWidth: CGFloat = 46
    private let totalWidth: CGFloat = 58
    private let columnGap: CGFloat = 10

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            log
            Rectangle().fill(Theme.line).frame(height: 1)
            breakdown
            actions
        }
        .padding(22)
        .frame(width: 500)
        .foregroundStyle(Theme.ink)
        .background(Theme.window)
        .windowAppearance(model.settings.appearance)
        .onAppear { model.refreshSummary() } // "today" rolls over at midnight
        .task(id: CardInputs(summary: model.summary, hiddenApps: model.settings.shareHiddenApps)) {
            // re-render the cards whenever the numbers or the ticked apps change
            let data = cardData
            cardURL = ShareCard.png(for: data, now: Date())
            harvestURL = ShareCard.harvestPNG(for: data, now: Date())
            cardsRendered = true
        }
    }

    private var cardData: ShareCardData {
        ShareCardData(records: model.records, now: Date(), hiddenApps: model.settings.shareHiddenApps)
    }

    // MARK: Week

    /// Any time on the last day shown.
    private var weekEnd: Date {
        Calendar.current.date(byAdding: .day, value: -7 * weeksBack, to: Date()) ?? Date()
    }

    private var week: [DayLog] {
        weeksBack == 0 ? model.week : DayLog.week(records: model.records, now: weekEnd)
    }

    private var hasEarlierSessions: Bool {
        guard let firstDay = week.first?.day else { return false }
        return model.records.contains { $0.start < firstDay }
    }

    private var weekTitle: String {
        guard weeksBack > 0, let first = week.first?.day, let last = week.last?.day else { return "last 7 days" }
        return (first..<last).formatted(.interval.day().month(.abbreviated))
    }

    private var weekSessions: Int {
        week.reduce(0) { $0 + $1.blocks.filter(\.completed).count }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(TimeFormat.duration(week.reduce(0) { $0 + $1.seconds })).font(.system(size: 26, weight: .bold))
            Text("\(weekTitle), \(weekSessions) \(weekSessions == 1 ? "session" : "sessions")")
                .font(.callout)
                .foregroundStyle(Theme.muted)
            Spacer()
            stepButton("chevron.left", "Earlier week", enabled: hasEarlierSessions) { weeksBack += 1 }
            stepButton("chevron.right", "Later week", enabled: weeksBack > 0) { weeksBack -= 1 }
        }
    }

    private func stepButton(_ symbol: String, _ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .frame(width: 24, height: 24)
                .background(Theme.button, in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .help(title)
        .accessibilityLabel(title)
    }

    private var log: some View {
        let week = self.week
        let session = weeksBack == 0 ? model.session : nil
        let axis = HourAxis(blocks: week.flatMap(\.blocks) + [session?.block].compactMap { $0 }, hours: model.settings.workingHours)
        let best = FocusInsights.bestHours(records: model.records)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: columnGap) {
                Color.clear.frame(width: dayWidth, height: 1)
                HourLabels(axis: axis)
                Color.clear.frame(width: totalWidth, height: 1)
            }
            VStack(spacing: 0) {
                ForEach(week) { day in
                    let isToday = weeksBack == 0 && day.id == week.last?.id
                    Rectangle().fill(Theme.line).frame(height: 1)
                    HStack(spacing: columnGap) {
                        Text(isToday ? "Today" : day.day.formatted(.dateTime.weekday(.abbreviated)))
                            .fontWeight(isToday ? .bold : .regular)
                            .frame(width: dayWidth, alignment: .leading)
                        TimelineTrack(blocks: day.blocks, session: isToday ? session : nil, axis: axis,
                                      settings: model.settings, records: model.records,
                                      setLabel: { model.setLabel($0, forRecord: $1) }, delete: { model.delete($0) })
                            .frame(height: 22)
                        Text(TimeFormat.duration(day.seconds))
                            .monospacedDigit()
                            .frame(width: totalWidth, alignment: .trailing)
                    }
                    .frame(height: 35)
                }
            }
            .background(alignment: .leading) { bestHoursBand(best, axis: axis) }
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 3).fill(Theme.band).frame(width: 12, height: 12)
                Text("Best hours")
                if let best {
                    Text(TimeFormat.hourRange(start: best)).fontWeight(.semibold).foregroundStyle(Theme.ink)
                } else {
                    Text("after \(FocusInsights.minimumSessions) sessions")
                }
                Spacer()
                Text("Click a session to relabel or delete it")
            }
            .font(.callout)
            .foregroundStyle(Theme.muted)
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    private func bestHoursBand(_ best: Int?, axis: HourAxis) -> some View {
        if let best {
            GeometryReader { geo in
                let track = geo.size.width - dayWidth - totalWidth - columnGap * 2
                let from = axis.x(Double(best), in: track)
                let to = axis.x(Double(best + 2), in: track)
                RoundedRectangle(cornerRadius: 6)
                    .fill(Theme.band)
                    .frame(width: max(to - from, 0), height: geo.size.height)
                    .offset(x: dayWidth + columnGap + from)
            }
        }
    }

    // MARK: Labels and apps

    private var breakdown: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(showsApps ? "Top apps" : "Labels").font(.headline)
                Spacer()
                Button(showsApps ? "Show labels" : "Show apps") { showsApps.toggle() }
                    .buttonStyle(.plain)
                    .underline()
                    .foregroundStyle(Theme.muted)
            }
            if showsApps {
                appRows(FocusInsights.topApps(records: model.records, now: weekEnd))
            } else {
                labelRows(FocusInsights.weekLabels(records: model.records, now: weekEnd))
            }
        }
    }

    @ViewBuilder
    private func labelRows(_ labels: [LabelTime]) -> some View {
        if labels.isEmpty {
            Text("Finish a session to see where your time goes").foregroundStyle(Theme.muted)
        } else {
            ForEach(labels) { item in
                HStack(spacing: 9) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(model.settings.color(for: item.label)))
                        .frame(width: 12, height: 12)
                    Text(item.label ?? "No label")
                        .lineLimit(1)
                        .foregroundStyle(item.label == nil ? Theme.muted : Theme.ink)
                    Spacer()
                    Text("\(item.sessions) \(item.sessions == 1 ? "session" : "sessions")").foregroundStyle(Theme.muted)
                    Text(TimeFormat.duration(item.seconds))
                        .fontWeight(.semibold)
                        .monospacedDigit()
                        .frame(width: 62, alignment: .trailing)
                }
            }
        }
    }

    @ViewBuilder
    private func appRows(_ top: [AppTime]) -> some View {
        if top.isEmpty {
            Text("No app data yet").foregroundStyle(Theme.muted)
        } else {
            ForEach(top) { app in
                HStack(spacing: 9) {
                    Toggle("Show \(app.name) on share card", isOn: shownOnCard(app.name))
                        .toggleStyle(.checkbox)
                        .labelsHidden()
                        .help("Show on share card")
                    Text(app.name).frame(width: 130, alignment: .leading).lineLimit(1)
                    GeometryReader { geo in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Theme.muted)
                            .frame(width: geo.size.width * CGFloat(app.seconds) / CGFloat(max(top[0].seconds, 1)))
                    }
                    .frame(height: 8)
                    Text(TimeFormat.duration(app.seconds))
                        .fontWeight(.semibold)
                        .monospacedDigit()
                        .frame(width: 62, alignment: .trailing)
                }
            }
        }
    }

    private func shownOnCard(_ app: String) -> Binding<Bool> {
        Binding(
            get: { !model.settings.shareHiddenApps.contains(app) },
            set: { shown in
                if shown { model.settings.shareHiddenApps.remove(app) } else { model.settings.shareHiddenApps.insert(app) }
            }
        )
    }

    // MARK: Sharing

    private var actions: some View {
        HStack(spacing: 8) {
            Text("All time").foregroundStyle(Theme.muted)
            Text(TimeFormat.duration(model.summary.allTimeSeconds)).fontWeight(.semibold)
            Spacer()
            if weeksBack > 0 {
                // the cards always cover the last 7 days, so sharing waits until they're showing
                Button("Back to last 7 days") { weeksBack = 0 }.buttonStyle(PillButtonStyle())
            } else if let cardURL {
                Menu {
                    ForEach(StickerStyle.allCases) { style in
                        Button(style.title) { copySticker(style) }
                    }
                } label: {
                    Text(stickerCopied ? "Copied" : "Copy sticker")
                }
                .menuStyle(.button)
                .buttonStyle(PillButtonStyle(opensMenu: true))
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Copy your week without a background, to paste into an Instagram Story")

                Menu {
                    ShareLink("Share Week Card", item: cardURL)
                    Button("Save Week Card…") { save(cardURL) }
                    if let harvestURL, weekSessions > 0 {
                        Divider()
                        ShareLink("Share Harvest Card", item: harvestURL)
                        Button("Save Harvest Card…") { save(harvestURL) }
                    }
                } label: {
                    Text("Share week")
                }
                .menuStyle(.button)
                .buttonStyle(PillButtonStyle(solid: true, opensMenu: true))
                .menuIndicator(.hidden)
                .fixedSize()
            } else if cardsRendered {
                Text("Couldn't create the share image").font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    private func copySticker(_ style: StickerStyle) {
        guard ShareCard.copySticker(for: cardData, style: style) else { return }
        stickerCopied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            stickerCopied = false
        }
    }

    private func save(_ cardURL: URL) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = cardURL.lastPathComponent
        panel.allowedContentTypes = [.png]
        guard panel.runModal() == .OK, let destination = panel.url else { return }
        do {
            // Atomic, so a failed save leaves any file already there untouched.
            try Data(contentsOf: cardURL).write(to: destination, options: .atomic)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}

private struct CardInputs: Equatable {
    let summary: StatsSummary
    let hiddenApps: Set<String>
}
