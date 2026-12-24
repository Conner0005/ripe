import PomodoroCore
import SwiftUI

/// The focus session on the clock now, drawn at its full length and filling from left to right as it runs.
struct RunningSession: Equatable {
    let start: Double
    let length: Double
    let progress: Double
    let label: String?

    var block: DayLog.Block { DayLog.Block(start: start, length: length, label: label, completed: false) }
}

/// A day's sessions along the clock, coloured by label. Sessions ended early are fainter.
/// Clicking a session changes its label.
struct TimelineTrack: View {
    let blocks: [DayLog.Block]
    let session: RunningSession?
    let axis: HourAxis
    let settings: PomodoroSettings
    let records: [WorkRecord]
    let setLabel: (String?, Int) -> Void

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                ForEach(blocks.indices, id: \.self) { index in
                    saved(blocks[index], size: CGSize(width: width(of: blocks[index], in: geo.size.width), height: geo.size.height))
                        .offset(x: axis.x(blocks[index].start, in: geo.size.width))
                }
                if let session {
                    running(session, size: CGSize(width: width(of: session.block, in: geo.size.width), height: geo.size.height))
                        .offset(x: axis.x(session.start, in: geo.size.width))
                }
            }
        }
    }

    @ViewBuilder
    private func saved(_ block: DayLog.Block, size: CGSize) -> some View {
        let shape = RoundedRectangle(cornerRadius: 4)
            .fill(Color(settings.color(for: block.label)))
            .opacity(block.completed ? 1 : 0.45)
            .frame(width: size.width, height: size.height)
        if let index = block.record, records.indices.contains(index) {
            let title = "\(records[index].start.formatted(date: .omitted, time: .shortened)) · \(TimeFormat.duration(records[index].seconds))"
            Menu {
                Section(title) {
                    Picker("Label", selection: Binding(get: { block.label }, set: { setLabel($0, index) })) {
                        Text("No Label").tag(String?.none)
                        ForEach(choices(including: block.label), id: \.self) { Text($0).tag(String?.some($0)) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            } label: {
                shape
                    .frame(minWidth: 10, alignment: .leading) // very short sessions stay clickable
                    .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("\(block.label ?? "No label") · \(title). Click to change the label.")
            .accessibilityLabel("\(block.label ?? "No label"), \(title)")
        } else {
            shape
        }
    }

    /// A session can still have a label that has since been removed from the list.
    private func choices(including label: String?) -> [String] {
        guard let label, !settings.labels.contains(label) else { return settings.labels }
        return settings.labels + [label]
    }

    private func running(_ session: RunningSession, size: CGSize) -> some View {
        let color = Color(settings.color(for: session.label))
        return ZStack(alignment: .leading) {
            Theme.track // hides any earlier session that ends underneath
            color.opacity(0.25)
            color.frame(width: size.width * CGFloat(session.progress))
        }
        .frame(width: size.width, height: size.height)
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
