import Foundation

/// One day of focus, with each session placed at the time it started.
public struct DayLog: Equatable, Identifiable {
    public struct Block: Equatable {
        /// Hours since midnight, e.g. 10.5 for 10:30.
        public let start: Double
        /// Hours of focus. Pauses aren't stored, so a paused session looks shorter than it took.
        public let length: Double
        public let label: String?
        public let completed: Bool
        /// Position of the session in the saved records; nil if it isn't saved yet.
        public let record: Int?

        public var end: Double { start + length }

        public init(start: Double, length: Double, label: String?, completed: Bool, record: Int? = nil) {
            self.start = start
            self.length = min(length, 24 - start) // a session past midnight stays on the day it started
            self.label = label
            self.completed = completed
            self.record = record
        }
    }

    public let day: Date
    public let seconds: Int
    public let blocks: [Block]
    public var id: Date { day }

    /// The 7 days ending on `now`, oldest first.
    public static func week(records: [WorkRecord], now: Date, calendar: Calendar = .current) -> [DayLog] {
        let today = calendar.startOfDay(for: now)
        let byDay = Dictionary(grouping: records.indices) { calendar.startOfDay(for: records[$0].start) }
        return (0..<7).reversed().map { offset in
            let day = calendar.date(byAdding: .day, value: -offset, to: today)!
            let indices = (byDay[day] ?? []).sorted { records[$0].start < records[$1].start }
            return DayLog(day: day, seconds: indices.reduce(0) { $0 + records[$1].seconds }, blocks: indices.map {
                Block(start: hour(of: records[$0].start, calendar: calendar), length: Double(records[$0].seconds) / 3600,
                      label: records[$0].label, completed: records[$0].completed, record: $0)
            })
        }
    }

    /// Clock time as hours since midnight, so 10:30 is 10.5 even on days when the clocks change.
    public static func hour(of date: Date, calendar: Calendar = .current) -> Double {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        return Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
    }
}

/// The hours a timeline covers: 9am to 6pm, stretched to fit anything earlier or later.
public struct HourAxis: Equatable {
    public let start: Int
    public let end: Int

    public init(blocks: [DayLog.Block]) {
        start = blocks.reduce(9) { min($0, Int($1.start)) }
        end = min(blocks.reduce(18) { max($0, Int($1.end.rounded(.up))) }, 24)
    }

    /// Position of an hour along the axis, from 0 to 1.
    public func fraction(_ hour: Double) -> Double {
        min(max((hour - Double(start)) / Double(end - start), 0), 1)
    }

    /// Hours to label: few enough to stay readable.
    public var ticks: [Int] {
        let span = end - start
        return Array(stride(from: start, through: end, by: span <= 12 ? 3 : span <= 16 ? 4 : 6))
    }
}
