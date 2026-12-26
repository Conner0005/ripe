import Foundation

/// One day of focus, with each session placed at the time it started.
public struct DayLog: Equatable, Identifiable {
    /// Unbroken focus, in hours since midnight, e.g. 10.5 for 10:30.
    public struct Piece: Equatable {
        public let start: Double
        public let end: Double

        public init(start: Double, end: Double) {
            self.start = start
            self.end = end
        }
    }

    public struct Block: Equatable {
        /// One per stretch of focus, in order and never empty; the gaps between them are pauses.
        public let pieces: [Piece]
        public let label: String?
        public let completed: Bool
        /// Position of the session in the saved records; nil if it isn't saved yet.
        public let record: Int?

        public var start: Double { pieces[0].start }
        public var end: Double { pieces[pieces.count - 1].end }

        public init(start: Double, length: Double, label: String?, completed: Bool, record: Int? = nil) {
            // A session past midnight stays on the day it started.
            pieces = [Piece(start: start, end: min(start + length, 24))]
            self.label = label
            self.completed = completed
            self.record = record
        }

        init(_ record: WorkRecord, at index: Int, calendar: Calendar) {
            let pieces = DayLog.pieces(of: record.spans ?? [], calendar: calendar)
            let hour = DayLog.hour(of: record.start, calendar: calendar)
            self.pieces = pieces.isEmpty ? [Piece(start: hour, end: min(hour + Double(record.seconds) / 3600, 24))] : pieces
            label = record.label
            completed = record.completed
            self.record = index
        }
    }

    /// Places stretches of focus on the day the first one started, cut off at midnight.
    public static func pieces(of spans: [FocusSpan], calendar: Calendar = .current) -> [Piece] {
        guard let first = spans.first else { return [] }
        let base = hour(of: first.start, calendar: calendar)
        return spans.compactMap { span in
            let start = base + span.start.timeIntervalSince(first.start) / 3600
            return start < 24 ? Piece(start: start, end: min(start + Double(span.seconds) / 3600, 24)) : nil
        }
    }

    public let day: Date
    public let seconds: Int
    public let blocks: [Block]
    public var id: Date { day }

    /// Whether `now` is still the day this log is for.
    public func isToday(now: Date, calendar: Calendar = .current) -> Bool {
        day == calendar.startOfDay(for: now)
    }

    /// The 7 days ending on `now`, oldest first.
    public static func week(records: [WorkRecord], now: Date, calendar: Calendar = .current) -> [DayLog] {
        let today = calendar.startOfDay(for: now)
        let byDay = Dictionary(grouping: records.indices) { calendar.startOfDay(for: records[$0].start) }
        return (0..<7).reversed().map { offset in
            let day = calendar.date(byAdding: .day, value: -offset, to: today)!
            let indices = (byDay[day] ?? []).sorted { records[$0].start < records[$1].start }
            return DayLog(day: day, seconds: indices.reduce(0) { $0 + records[$1].seconds }, blocks: indices.map {
                Block(records[$0], at: $0, calendar: calendar)
            })
        }
    }

    /// Clock time as hours since midnight, so 10:30 is 10.5 even on days when the clocks change.
    public static func hour(of date: Date, calendar: Calendar = .current) -> Double {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        return Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
    }
}

/// The hours a timeline covers: the user's working hours, stretched to fit anything earlier or later.
public struct HourAxis: Equatable {
    public let start: Int
    public let end: Int

    public init(blocks: [DayLog.Block], hours: ClosedRange<Int>) {
        start = blocks.reduce(hours.lowerBound) { min($0, Int($1.start)) }
        end = min(blocks.reduce(hours.upperBound) { max($0, Int($1.end.rounded(.up))) }, 24)
    }

    /// Position of an hour along the axis, from 0 to 1.
    public func fraction(_ hour: Double) -> Double {
        min(max((hour - Double(start)) / Double(end - start), 0), 1)
    }

    /// Hours to label: at most five, evenly spaced, and including the last hour when it divides evenly.
    public var ticks: [Int] {
        let span = end - start
        let steps = (1...6).filter { span <= $0 * 4 }
        let step = steps.first { span % $0 == 0 } ?? steps.first ?? 6
        return Array(stride(from: start, through: end, by: step))
    }
}
