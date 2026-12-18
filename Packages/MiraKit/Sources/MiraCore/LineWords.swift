import Foundation

/// The words that say what a line is about, for filing that learns.
///
/// "Call the vet today at 3" and "call vet tomorrow" are about the same thing: {call, vet}.
/// Small words, days, times and numbers are left out, since they change from line to line
/// while the thing stays the same.
public enum LineWords {
    static let skip: Set<String> = [
        "a", "an", "the", "to", "for", "on", "at", "in", "by", "with", "my", "our", "and", "or", "of",
        "is", "be", "it", "this", "that", "from", "up", "about", "into", "need", "needs", "remember",
        "today", "tonight", "tomorrow", "yesterday", "morning", "afternoon", "evening", "night",
        "next", "week", "weekend", "month", "every", "each", "day", "daily",
        "am", "pm", "noon", "midnight", "o'clock", "oclock", "min", "mins", "hour", "hours",
        "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
        "mon", "tue", "tues", "wed", "thu", "thur", "thurs", "fri", "sat", "sun",
        "january", "february", "march", "april", "may", "june", "july", "august", "september",
        "october", "november", "december", "jan", "feb", "mar", "apr", "jun", "jul", "aug",
        "sep", "sept", "oct", "nov", "dec",
    ]

    /// The line's content words, lowercased.
    public static func of(_ text: String) -> Set<String> {
        let lowered = text.lowercased()
        var out: Set<String> = []
        for raw in lowered.split(whereSeparator: { !$0.isLetter && $0 != "'" }) {
            var w = String(raw).trimmingCharacters(in: CharacterSet(charactersIn: "'"))
            if w.hasSuffix("'s") { w.removeLast(2) }
            guard w.count >= 2, !skip.contains(w) else { continue }
            out.insert(w)
        }
        return out
    }

    /// The words as stored on a rule: sorted, joined by spaces.
    public static func key(_ words: Set<String>) -> String { words.sorted().joined(separator: " ") }

    /// How well a rule's words fit a line, 0 to 1. A rule of one or two words needs all of them;
    /// a longer one needs two thirds, so "pick up dry cleaning" still fits "dry cleaning pickup".
    public static func fit(rule: Set<String>, line: Set<String>) -> Double {
        guard !rule.isEmpty, !line.isEmpty else { return 0 }
        let shared = Double(rule.intersection(line).count)
        let share = shared / Double(rule.count)
        if rule.count <= 2 { return share == 1 ? 1 : 0 }
        return shared * 3 >= Double(rule.count) * 2 ? share : 0
    }
}
