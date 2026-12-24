import Foundation

public struct WorkRecord: Codable, Equatable {
    public let start: Date
    public let seconds: Int
    public let completed: Bool
    /// Seconds per front app, summing to `seconds`. Nil for older records or when tracking is off.
    public let apps: [String: Int]?
    /// What the user was working on; nil when no label was picked, or for older records.
    public let label: String?

    public init(start: Date, seconds: Int, completed: Bool, apps: [String: Int]? = nil, label: String? = nil) {
        self.start = start
        self.seconds = seconds
        self.completed = completed
        self.apps = apps
        self.label = label
    }
}
