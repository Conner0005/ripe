import Foundation

/// Where each tomato sits in the basket: a triangular pile, filled from the bottom row up.
/// Units are tomato diameters, with x from the pile's left edge and y up from its base.
public struct HarvestPile: Equatable {
    public struct Slot: Equatable {
        public let x: Double
        public let y: Double
    }

    public static let minimumColumns = 5
    /// Vertical distance between rows when circles nest into the gaps below.
    public static let rowHeight = 3.0.squareRoot() / 2

    /// Tomatoes that fit side by side in the bottom row; grows with the count.
    public let columns: Int
    public let slots: [Slot]

    public init(count: Int) {
        var columns = Self.minimumColumns
        while columns * (columns + 1) / 2 < count { columns += 1 }
        self.columns = columns

        var slots: [Slot] = []
        var row = 0
        while slots.count < count {
            let capacity = columns - row
            let filled = min(capacity, count - slots.count)
            let firstSlot = (capacity - filled) / 2 // centre a part-filled row without leaving the grid
            for column in 0..<filled {
                slots.append(Slot(x: Double(row) / 2 + Double(firstSlot + column) + 0.5,
                                  y: Double(row) * Self.rowHeight + 0.5))
            }
            row += 1
        }
        self.slots = slots
    }
}
