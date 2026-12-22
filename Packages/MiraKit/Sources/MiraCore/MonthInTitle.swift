import Foundation

/// A month named in an undated task's title ("send money (june)", "dec rent"), read as a date
/// Mira can offer: the last day of the next such month from today, so in December "december"
/// is this December and "march" is next March. Only ever offered, never set without her tap
/// (astrid, Dec 21: "December should be up next").
public enum MonthInTitle {
    private static let names: [(String, Int)] = [
        ("january", 1), ("jan", 1), ("february", 2), ("feb", 2), ("march", 3), ("mar", 3),
        ("april", 4), ("apr", 4), ("june", 6), ("jun", 6), ("july", 7), ("jul", 7),
        ("august", 8), ("aug", 8), ("september", 9), ("sept", 9), ("sep", 9),
        ("october", 10), ("oct", 10), ("november", 11), ("nov", 11), ("december", 12), ("dec", 12),
    ]

    /// The month a title names, 1–12, or nil. "May" counts only in brackets ("(may)"), since
    /// "may" is mostly the verb. Two different months named: nil, as it isn't clear which.
    public static func month(in title: String) -> Int? {
        let lower = title.lowercased()
        let words = lower.split { !$0.isLetter }.map(String.init)
        var found = Set<Int>()
        for w in words { if let m = names.first(where: { $0.0 == w })?.1 { found.insert(m) } }
        if lower.contains("(may)") { found.insert(5) }
        return found.count == 1 ? found.first : nil
    }

    /// The date to offer: that month's last day, this year if the month hasn't ended, else next.
    public static func suggestion(for title: String, today: LocalDay) -> LocalDay? {
        guard let m = month(in: title) else { return nil }
        let year = m >= today.month ? today.year : today.year + 1
        return LocalDay(year: year, month: m, day: LocalDay.daysIn(month: m, year: year))
    }
}
