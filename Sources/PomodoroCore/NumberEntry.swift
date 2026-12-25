import Foundation

/// Reads a whole number someone typed into a settings field.
public enum NumberEntry {
    /// The nearest allowed value, or nil if the text isn't a whole number.
    public static func value(from text: String, in range: ClosedRange<Int>) -> Int? {
        let text = text.trimmingCharacters(in: .whitespaces)
        let digits = text.hasPrefix("-") ? text.dropFirst() : text[...]
        guard !digits.isEmpty, digits.allSatisfy({ "0"..."9" ~= $0 }) else { return nil }
        // Too many digits for an Int is still a number, just far outside the range.
        let number = Int(text) ?? (text.hasPrefix("-") ? Int.min : Int.max)
        return min(max(number, range.lowerBound), range.upperBound)
    }
}
