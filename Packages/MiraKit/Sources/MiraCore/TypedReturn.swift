import Foundation

/// Return in the notebook's text field: iOS can report one press twice (as the field's submit
/// and as a new line in its text), so the same line arriving again at once is the same press.
public enum TypedReturn {
    public struct Last: Equatable, Sendable {
        public var text: String
        public var at: Date
        public init(text: String, at: Date) { self.text = text; self.at = at }
    }

    /// Whether `text`, arriving `now`, is a new line to add, not the press just handled again.
    public static func isNew(_ text: String, after last: Last?, now: Date) -> Bool {
        guard !text.isEmpty else { return false }
        guard let last, last.text == text else { return true }
        return now.timeIntervalSince(last.at) > 1
    }
}
