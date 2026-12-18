import Foundation

/// Reads the plain words people type into date and time fields:
/// "next fri", "jan 9", "3/14", "in 3 days", "6:40pm", "noon".
///
/// The shared pickers use it for their type-in field, and the rules-first parser
/// in MiraParse builds on it in phase 2.
public enum WhenParser {
    private static let monthNames = ["january", "february", "march", "april", "may", "june", "july",
                                     "august", "september", "october", "november", "december"]
    private static let dayNames = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]

    /// A day from text, relative to `today`. Dates without a year that already passed roll to next year.
    public static func day(_ text: String, today: LocalDay) -> LocalDay? {
        let t = normalize(text)
        guard !t.isEmpty else { return nil }

        switch t {
        case "today", "tonight": return today
        case "tomorrow", "tmrw", "tmr": return today.adding(days: 1)
        case "next week":
            let ahead = (Weekday.monday.rawValue - today.weekday.rawValue + 7) % 7
            return today.adding(days: ahead == 0 ? 7 : ahead)
        case "next month":
            return today.firstOfMonth.addingClamped(months: 1)
        default: break
        }

        let words = t.split(separator: " ").map(String.init)

        // in 3 days / in 2 weeks / in 1 month
        if words.count == 3, words[0] == "in", let n = Int(words[1]) {
            if words[2].hasPrefix("day") { return today.adding(days: n) }
            if words[2].hasPrefix("week") { return today.adding(days: n * 7) }
            if words[2].hasPrefix("month") { return today.addingClamped(months: n) }
        }

        // fri / next fri / this friday
        var dayWord = words
        if dayWord.count == 2, dayWord[0] == "next" || dayWord[0] == "this" { dayWord.removeFirst() }
        if dayWord.count == 1, dayWord[0].count >= 2, Int(dayWord[0]) == nil,
           let i = dayNames.firstIndex(where: { $0.hasPrefix(dayWord[0]) }) {
            let ahead = (i - today.weekday.rawValue + 7) % 7
            return today.adding(days: ahead == 0 ? 7 : ahead)
        }

        // jan / jan 9 / jan 9 2027 / 9 jan
        if let m = month(words.first ?? "") {
            if words.count == 1 { return rolled(year: today.year, month: m, day: 1, explicitYear: false, today: today) }
            if words.count >= 2, let d = Int(words[1]) {
                if words.count == 3, let y = Int(words[2]) {
                    return LocalDay(year: y, month: m, day: d)
                }
                if words.count == 2 { return rolled(year: today.year, month: m, day: d, explicitYear: false, today: today) }
            }
        }
        if words.count == 2, let d = Int(words[0]), let m = month(words[1]) {
            return rolled(year: today.year, month: m, day: d, explicitYear: false, today: today)
        }

        // 3/14 or 3/14/27
        if words.count == 1, t.contains("/") {
            let p = t.split(separator: "/").compactMap { Int($0) }
            if p.count == 2 { return rolled(year: today.year, month: p[0], day: p[1], explicitYear: false, today: today) }
            if p.count == 3 { return LocalDay(year: p[2] < 100 ? 2000 + p[2] : p[2], month: p[0], day: p[1]) }
        }

        // 2027-01-09
        if let iso = LocalDay(iso: t) { return iso }

        // 24 / 24th: that day this month, or next month if it passed
        if words.count == 1 {
            let digits = t.trimmingCharacters(in: CharacterSet(charactersIn: "stndrh"))
            if let d = Int(digits), digits.count <= 2 {
                if let thisMonth = LocalDay(year: today.year, month: today.month, day: d), thisMonth >= today {
                    return thisMonth
                }
                let next = today.firstOfMonth.addingClamped(months: 1)
                return LocalDay(year: next.year, month: next.month, day: d)
            }
        }
        return nil
    }

    /// Minutes after midnight from text. A bare 1 to 6 means PM, as it does in a planner.
    public static func minute(_ text: String) -> Int? {
        let t = text.lowercased().filter { !$0.isWhitespace }
        guard !t.isEmpty else { return nil }
        if t == "noon" { return 12 * 60 }
        if t == "midnight" { return 0 }

        var rest = Substring(t)
        var period: Character?
        if rest.hasSuffix("am") || rest.hasSuffix("pm") {
            period = rest[rest.index(rest.endIndex, offsetBy: -2)]
            rest = rest.dropLast(2)
        } else if rest.hasSuffix("a") || rest.hasSuffix("p") {
            period = rest.last
            rest = rest.dropLast()
        }

        var hour: Int, minute = 0
        if let colon = rest.firstIndex(of: ":") {
            guard let h = Int(rest[..<colon]), let m = Int(rest[rest.index(after: colon)...]),
                  rest[rest.index(after: colon)...].count == 2 else { return nil }
            hour = h; minute = m
        } else if rest.count == 3 || rest.count == 4, let all = Int(rest) {
            hour = all / 100; minute = all % 100
        } else if let h = Int(rest), rest.count <= 2 {
            hour = h
        } else {
            return nil
        }
        guard minute <= 59, hour <= 23 else { return nil }
        if period == "p" && hour < 12 { hour += 12 }
        if period == "a" && hour == 12 { hour = 0 }
        if period == nil && (1...6).contains(hour) { hour += 12 }
        return hour * 60 + minute
    }

    private static func normalize(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: ".", with: " ")
            .replacingOccurrences(of: ",", with: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    private static func month(_ word: String) -> Int? {
        guard word.count >= 3, let i = monthNames.firstIndex(where: { $0.hasPrefix(word) }) else { return nil }
        return i + 1
    }

    private static func rolled(year: Int, month: Int, day: Int, explicitYear: Bool, today: LocalDay) -> LocalDay? {
        guard let d = LocalDay(year: year, month: month, day: day) else { return nil }
        if !explicitYear && d < today { return LocalDay(year: year + 1, month: month, day: day) }
        return d
    }
}
