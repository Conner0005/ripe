import AppKit
import Charts
import PomodoroCore
import SwiftUI
import UniformTypeIdentifiers

struct StatsView: View {
    @ObservedObject var model: AppModel
    @State private var cardURL: URL?
    @State private var harvestURL: URL?
    @State private var stickerCopied = false
    @State private var breakdown = Breakdown.apps

    var body: some View {
        let summary = model.summary
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                tile("Today", TimeFormat.duration(summary.todaySeconds), "\(summary.todaySessions) sessions")
                tile("Last 7 days", TimeFormat.duration(summary.weekSeconds), " ")
                tile("All time", TimeFormat.duration(summary.allTimeSeconds), "\(summary.allTimeSessions) sessions")
            }
            Chart(summary.last7Days) { day in
                BarMark(
                    x: .value("Day", day.day, unit: .day),
                    y: .value("Minutes", day.seconds / 60)
                )
            }
            .chartYAxisLabel("Minutes")
            .frame(height: 180)
            Divider()
            insights
            Divider()
            harvest
            Divider()
            HStack {
                Text("Week card").font(.headline)
                Spacer()
                if let cardURL {
                    ShareLink(item: cardURL) { Label("Share…", systemImage: "square.and.arrow.up") }
                    Button("Save Image…") { save(cardURL) }
                    Menu(stickerCopied ? "Copied" : "Copy Sticker") {
                        ForEach(StickerStyle.allCases) { style in
                            Button(style.title) { copySticker(style) }
                        }
                    }
                    .fixedSize()
                    .help("Copy your week without a background, to paste into an Instagram Story")
                } else {
                    Text("Couldn't create the share image").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(20)
        .frame(width: 460)
        .onAppear { model.refreshSummary() } // "today" rolls over at midnight
        .task(id: CardInputs(summary: model.summary, hiddenApps: model.settings.shareHiddenApps)) {
            // re-render the card whenever the numbers or the ticked apps change
            let data = ShareCardData(records: model.records, now: Date(), hiddenApps: model.settings.shareHiddenApps)
            cardURL = ShareCard.png(for: data, now: Date())
            harvestURL = ShareCard.harvestPNG(for: data, now: Date())
        }
    }

    private var insights: some View {
        let records = model.records
        let best = FocusInsights.bestHours(records: records)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Best focus hours", systemImage: "sun.max.fill")
                Spacer()
                Text(best.map(TimeFormat.hourRange) ?? "after \(FocusInsights.minimumSessions) sessions")
                    .foregroundStyle(best == nil ? .secondary : .primary)
            }
            HStack {
                Text("Top this week").font(.headline)
                Spacer()
                Picker("Show", selection: $breakdown) {
                    ForEach(Breakdown.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            switch breakdown {
            case .apps: appRows(FocusInsights.topApps(records: records, now: Date()))
            case .labels: labelRows(FocusInsights.topLabels(records: records, now: Date()))
            }
        }
    }

    @ViewBuilder
    private func appRows(_ top: [AppTime]) -> some View {
        if top.isEmpty {
            Text("No app data yet").foregroundStyle(.secondary)
        } else {
            ForEach(top) { app in appRow(app, max: top[0].seconds) }
        }
    }

    @ViewBuilder
    private func labelRows(_ top: [LabelTime]) -> some View {
        if top.isEmpty {
            Text("Pick a label in the menu bar window to see its time here").foregroundStyle(.secondary)
        } else {
            ForEach(top) { label in
                HStack(spacing: 8) {
                    Text(label.name).frame(width: 140, alignment: .leading).lineLimit(1)
                    bar(label.seconds, max: top[0].seconds)
                }
                .font(.callout)
            }
        }
    }

    private var harvest: some View {
        let count = ShareCardData(records: model.records, now: Date()).weekSessions
        return HStack(spacing: 16) {
            HarvestBasketView(count: count, width: 110)
            VStack(alignment: .leading, spacing: 8) {
                Text("This week's harvest").font(.headline)
                Text(count == 0
                     ? "Finish a session to pick your first tomato."
                     : "\(count) \(count == 1 ? "tomato" : "tomatoes"), one for every finished session")
                    .foregroundStyle(.secondary)
                if let harvestURL, count > 0 {
                    HStack {
                        ShareLink(item: harvestURL) { Label("Share…", systemImage: "square.and.arrow.up") }
                        Button("Save Image…") { save(harvestURL) }
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func appRow(_ app: AppTime, max: Int) -> some View {
        HStack(spacing: 8) {
            Toggle("Show \(app.name) on share card", isOn: shownOnCard(app.name))
                .toggleStyle(.checkbox)
                .labelsHidden()
                .help("Show on share card")
            Text(app.name).frame(width: 120, alignment: .leading).lineLimit(1)
            bar(app.seconds, max: max)
        }
        .font(.callout)
    }

    @ViewBuilder
    private func bar(_ seconds: Int, max: Int) -> some View {
        GeometryReader { geo in
            RoundedRectangle(cornerRadius: 3)
                .fill(Color(red: 0.93, green: 0.33, blue: 0.27))
                .frame(width: geo.size.width * CGFloat(seconds) / CGFloat(Swift.max(max, 1)))
        }
        .frame(height: 8)
        Text(TimeFormat.duration(seconds)).monospacedDigit().frame(width: 60, alignment: .trailing)
    }

    private func shownOnCard(_ app: String) -> Binding<Bool> {
        Binding(
            get: { !model.settings.shareHiddenApps.contains(app) },
            set: { shown in
                if shown { model.settings.shareHiddenApps.remove(app) } else { model.settings.shareHiddenApps.insert(app) }
            }
        )
    }

    private func copySticker(_ style: StickerStyle) {
        let data = ShareCardData(records: model.records, now: Date(), hiddenApps: model.settings.shareHiddenApps)
        guard ShareCard.copySticker(for: data, style: style) else { return }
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

    private func tile(_ title: String, _ value: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.bold()).monospacedDigit()
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
    }
}

private enum Breakdown: String, CaseIterable, Identifiable {
    case apps = "Apps", labels = "Labels"

    var id: Self { self }
}

private struct CardInputs: Equatable {
    let summary: StatsSummary
    let hiddenApps: Set<String>
}
