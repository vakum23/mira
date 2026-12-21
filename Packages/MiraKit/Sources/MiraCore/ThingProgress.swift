import Foundation

/// How far along a followed thing is, in the one wording Today's tile, the Now strip and the
/// widgets share (Q25).
extension WhereStopped {
    /// "p. 142 of 320", "ep. 3 of 10", "ch. 4 of 20"; "On page 142" or "3 so far" with no length.
    public static func shortLine(type: ItemType, reached: Double, total: Double?) -> String {
        let r = Int(reached)
        // No length known: plain words, not a bare "p. 12" that reads like something is missing.
        guard let total, total > 0 else {
            // Not started and no length: nothing to say, never "On page 0" (UX review P7).
            guard r > 0 else { return "" }
            return type == .book ? "On page \(r)" : "\(r) so far"
        }
        let word = switch type {
        case .book: "p."
        case .manga: "ch."
        default: "ep."
        }
        return "\(word) \(r) of \(Int(total))"
    }

    /// The short line, with a book's time left: "p. 142 of 320 · about 4h left".
    public static func progressLine(type: ItemType, reached: Double, total: Double?) -> String {
        let short = shortLine(type: type, reached: reached, total: total)
        guard !short.isEmpty, type == .book, let left = timeLeft(page: reached, total: total) else { return short }
        return "\(short) · \(left)"
    }
}
