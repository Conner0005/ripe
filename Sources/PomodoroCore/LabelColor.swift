import Foundation

/// A label's colour, with a brighter version for dark mode.
public struct LabelColor: Equatable {
    public let name: String
    public let light: RGB
    public let dark: RGB

    /// Settings store positions in this list: only ever add to the end.
    public static let palette: [LabelColor] = [
        LabelColor("Tomato", 0xD23B30, 0xF0645A),
        LabelColor("Amber", 0xF5B04C, 0xF7BC63),
        LabelColor("Leaf", 0x2F5D46, 0x6FB28C),
        LabelColor("Sky", 0x3F86C4, 0x6BB0EA),
        LabelColor("Plum", 0x7A4A8C, 0xB98ACB),
        LabelColor("Teal", 0x2A9D9A, 0x58C8C4),
        LabelColor("Rose", 0xE58AA6, 0xF0A3BB),
        LabelColor("Cocoa", 0x8A5A3C, 0xC79673),
    ]

    /// Sessions without a label.
    public static let none = LabelColor("Grey", 0x9AA6A6, 0x7D8987)

    private init(_ name: String, _ light: UInt32, _ dark: UInt32) {
        self.name = name
        self.light = RGB(hex: light)
        self.dark = RGB(hex: dark)
    }
}

extension RGB {
    public init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
