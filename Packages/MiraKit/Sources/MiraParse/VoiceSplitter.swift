import Foundation

/// Splits one breath of speech into the things said: "pick up cat food on the walk, and call mom
/// friday at 6" → two lines. Splits on commas, semicolons, "and then", "also" and a joining "and"
/// after a comma; a plain "and" inside one thing ("salt and pepper") stays.
public enum VoiceSplitter {
    public static func lines(_ speech: String) -> [String] {
        var text = speech.replacingOccurrences(of: "\n", with: ", ")
        for joiner in [", and then ", ", and ", " and then ", ", also ", " also ", ", then ", "; "] {
            text = text.replacingOccurrences(of: joiner, with: "|", options: .caseInsensitive)
        }
        return text.split(whereSeparator: { $0 == "|" || $0 == "," || $0 == "." })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count > 1 }
    }
}
