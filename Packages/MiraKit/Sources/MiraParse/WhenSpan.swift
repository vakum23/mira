import Foundation
import MiraCore

extension RuleParser {
    /// The span of days a line names, read by the same rules that give it its day: "this week",
    /// "by the end of the week" and "this weekend" are `.week` though the day they give is today
    /// (UX review W21/N23: the welcome listed "…this week" under Today). Nil for a single day.
    public static func span(in text: String, today: LocalDay) -> WelcomeGroup? {
        let lower = text.lowercased()
        guard let (_, range) = spanDay(in: lower, today: today) else { return nil }
        let words = lower[range]
        if words.contains("next") || words.contains("month") || words.contains("year") { return nil }
        return words.contains("week") ? .week : nil
    }

    /// "this week" on its own, not "this weekend" or "the end of the week" (which name a day). A
    /// line that says it has no day: it goes to Anytime, under This week (build 14, 5.8).
    public static func saysThisWeek(_ text: String) -> Bool {
        text.lowercased().range(of: #"\bthis\s+week\b"#, options: .regularExpression) != nil
    }
}
