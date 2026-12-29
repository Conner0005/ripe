import PomodoroCore
import SwiftUI

/// The focus session on the clock now, drawn from its start to when it should finish.
struct RunningSession: Equatable {
    let start: Double
    let end: Double
    /// The focus done so far.
    let pieces: [DayLog.Piece]
    let label: String?

    var block: DayLog.Block { DayLog.Block(start: start, length: end - start, label: label, completed: false) }
}

/// A day's sessions along the clock, coloured by label. Sessions ended early are fainter,
/// and pauses show as faint gaps.
/// Clicking a session offers to change its label or delete it.
struct TimelineTrack: View {
    let blocks: [DayLog.Block]
    let session: RunningSession?
    let axis: HourAxis
    let settings: PomodoroSettings
    let records: [WorkRecord]
    let setLabel: (String?, Int) -> Void
    let delete: (WorkRecord) -> Void

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                ForEach(blocks.indices, id: \.self) { index in
                    saved(blocks[index], total: geo.size.width, height: geo.size.height)
                        .offset(x: axis.x(blocks[index].start, in: geo.size.width))
                }
                if let session {
                    running(session, total: geo.size.width, height: geo.size.height)
                        .offset(x: axis.x(session.start, in: geo.size.width))
                }
            }
        }
    }

    @ViewBuilder
    private func saved(_ block: DayLog.Block, total: CGFloat, height: CGFloat) -> some View {
        let shape = focus(block.pieces, label: block.label, from: block.start, total: total)
            .frame(width: width(of: block, in: total), height: height, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .opacity(block.completed ? 1 : 0.45)
        if let index = block.record, records.indices.contains(index) {
            let title = summary(of: records[index])
            Menu {
                Section(title) {
                    Picker("Label", selection: Binding(get: { block.label }, set: { setLabel($0, index) })) {
                        Text("No Label").tag(String?.none)
                        ForEach(choices(including: block.label), id: \.self) { Text($0).tag(String?.some($0)) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Divider()
                Button("Delete Session…", role: .destructive) { delete(records[index]) }
            } label: {
                shape
                    .frame(minWidth: 10, alignment: .leading) // very short sessions stay clickable
                    .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(SteadyButtonStyle())
            .menuIndicator(.hidden)
            .fixedSize()
            .help("\(block.label ?? "No label") · \(title). Click to change the label or delete it.")
            .accessibilityLabel("\(block.label ?? "No label"), \(title)")
        } else {
            shape
        }
    }

    /// Solid where there was focus and faint where it was paused, starting from the hour `start`.
    private func focus(_ pieces: [DayLog.Piece], label: String?, from start: Double, total: CGFloat) -> some View {
        let color = Color(settings.color(for: label))
        let left = axis.x(start, in: total)
        return ZStack(alignment: .leading) {
            color.opacity(0.25)
            ForEach(pieces.indices, id: \.self) { index in
                let from = axis.x(pieces[index].start, in: total)
                color
                    .frame(width: max(axis.x(pieces[index].end, in: total) - from, 1))
                    .offset(x: from - left)
            }
        }
    }

    private func summary(of record: WorkRecord) -> String {
        let time = record.start.formatted(date: .omitted, time: .shortened)
        let paused = record.pausedSeconds >= 60 ? ", paused for \(TimeFormat.duration(record.pausedSeconds))" : ""
        return "\(time) · \(TimeFormat.duration(record.seconds))\(paused)"
    }

    /// A session can still have a label that has since been removed from the list.
    private func choices(including label: String?) -> [String] {
        guard let label, !settings.labels.contains(label) else { return settings.labels }
        return settings.labels + [label]
    }

    private func running(_ session: RunningSession, total: CGFloat, height: CGFloat) -> some View {
        focus(session.pieces, label: session.label, from: session.start, total: total)
            .frame(width: width(of: session.block, in: total), height: height, alignment: .leading)
            .background(Theme.track) // hides any earlier session that ends underneath
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.ink, lineWidth: 2).padding(-3))
    }

    /// Leaves a small gap between back-to-back sessions, but keeps very short ones visible.
    private func width(of block: DayLog.Block, in total: CGFloat) -> CGFloat {
        max(axis.x(block.end, in: total) - axis.x(block.start, in: total) - 1, 3)
    }
}

extension HourAxis {
    func x(_ hour: Double, in width: CGFloat) -> CGFloat { CGFloat(fraction(hour)) * width }
}

/// Hour labels that line up under or over a `TimelineTrack` of the same width.
struct HourLabels: View {
    let axis: HourAxis

    var body: some View {
        GeometryReader { geo in
            ForEach(axis.ticks, id: \.self) { hour in
                Text(TimeFormat.hour(hour))
                    .fixedSize()
                    // the first and last labels stay inside the track instead of centring on its ends
                    .position(x: min(max(axis.x(Double(hour), in: geo.size.width), 14), geo.size.width - 14),
                              y: geo.size.height / 2)
            }
        }
        .frame(height: 16)
        .font(.caption)
        .foregroundStyle(Theme.muted)
        .accessibilityHidden(true)
    }
}
