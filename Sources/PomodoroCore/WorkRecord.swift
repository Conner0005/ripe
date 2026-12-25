import Foundation

/// An unbroken stretch of focus.
public struct FocusSpan: Codable, Equatable {
    public let start: Date
    public let seconds: Int

    public init(start: Date, seconds: Int) {
        self.start = start
        self.seconds = seconds
    }
}

public struct WorkRecord: Codable, Equatable {
    public let start: Date
    public let seconds: Int
    public let completed: Bool
    /// Seconds per front app, summing to `seconds`. Nil for older records or when tracking is off.
    public let apps: [String: Int]?
    /// What the user was working on; nil when no label was picked, or for older records.
    public let label: String?
    /// The stretches of focus between pauses. Nil when there was no pause, or for older records.
    public let spans: [FocusSpan]?

    public init(start: Date, seconds: Int, completed: Bool, apps: [String: Int]? = nil, label: String? = nil, spans: [FocusSpan]? = nil) {
        self.start = start
        self.seconds = seconds
        self.completed = completed
        self.apps = apps
        self.label = label
        self.spans = spans
    }

    public func with(apps: [String: Int]?, label: String?) -> WorkRecord {
        WorkRecord(start: start, seconds: seconds, completed: completed, apps: apps, label: label, spans: spans)
    }

    /// Keeps the first `total` seconds of focus, dropping the rest from the end.
    func trimmed(to total: Int) -> WorkRecord {
        var left = total
        let kept = spans?.compactMap { span -> FocusSpan? in
            let seconds = min(span.seconds, left)
            left -= seconds
            return seconds > 0 ? FocusSpan(start: span.start, seconds: seconds) : nil
        }
        return WorkRecord(start: start, seconds: total, completed: completed,
                          apps: apps.flatMap { AppTally.scale($0, to: total) }, label: label, spans: kept)
    }

    /// Time spent paused between the first and last stretch of focus.
    public var pausedSeconds: Int {
        guard let spans, let last = spans.last else { return 0 }
        let elapsed = Int(last.start.timeIntervalSince(start).rounded()) + last.seconds
        return max(0, elapsed - spans.reduce(0) { $0 + $1.seconds })
    }
}
