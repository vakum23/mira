import Foundation

/// The one rule for "this text mentions this person": her name as a whole word, any case, so
/// "call Al" mentions Al and "also" and "Buy salt" don't (sweep 11). A name of more than one word
/// is matched as the whole phrase, on word edges too. Used by the parser, the person page and
/// the birthday card's gift idea.
public enum NameMatch {
    public static func mentions(_ text: String, name: String) -> Bool {
        range(of: name, in: text) != nil
    }

    /// Where the name first appears in the text as a whole word, for highlighting it.
    public static func range(of name: String, in text: String) -> Range<String.Index>? {
        // "🌿 peace" is written "peace" on a page and in a task.
        let n = name.withoutLeadingEmoji.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { return nil }
        var from = text.startIndex
        while let r = text.range(of: n, options: [.caseInsensitive, .diacriticInsensitive], range: from..<text.endIndex) {
            let before = r.lowerBound == text.startIndex ? nil : text[text.index(before: r.lowerBound)]
            let after = r.upperBound == text.endIndex ? nil : text[r.upperBound]
            if !isWordChar(before) && !isWordChar(after) { return r }
            from = text.index(after: r.lowerBound)
        }
        return nil
    }

    /// The names from `names` that the text mentions.
    public static func mentioned(in text: String, among names: [String]) -> [String] {
        names.filter { mentions(text, name: $0) }
    }

    private static func isWordChar(_ c: Character?) -> Bool {
        guard let c else { return false }
        return c.isLetter || c.isNumber || c == "_"
    }
}
