import Foundation

/// One thing on the Ahead timeline: a deadline, a birthday, a plan that runs several days.
public struct AheadItem: Identifiable, Equatable, Sendable {
    public enum Kind: String, Sendable { case hard, soft, birthday, span, event }
    public var id: String
    public var day: LocalDay
    public var title: String
    public var kind: Kind
    /// "hard deadline · social club", "Birthdays", "multi-day · Jan 8 – Jan 15".
    public var detail: String

    public init(id: String, day: LocalDay, title: String, kind: Kind, detail: String) {
        self.id = id; self.day = day; self.title = title; self.kind = kind; self.detail = detail
    }
}

/// The Ahead view (prototype `timeline`): what's coming from today for about a year, oldest
/// first, grouped by month, with how far off each is. A phone shows the first eight until
/// "+N more".
public enum Ahead {
    public struct Month: Identifiable, Equatable, Sendable {
        public var id: String { "\(year)-\(month)" }
        public var year: Int
        public var month: Int
        /// Show the year beside the month: the first month of a new year on the timeline.
        public var showsYear: Bool
        public var items: [AheadItem]
    }

    public static let days = 380
    public static let phoneCap = 8

    public static func months(_ items: [AheadItem], today: LocalDay, cap: Int? = nil) -> (months: [Month], more: Int) {
        let end = today.adding(days: days)
        var all = items.filter { $0.day >= today && $0.day <= end }
        all.sort { ($0.day, $0.title) < ($1.day, $1.title) }
        let more = cap.map { max(0, all.count - $0) } ?? 0
        if let cap { all = Array(all.prefix(cap)) }
        var out: [Month] = []
        for item in all {
            if out.last?.year == item.day.year && out.last?.month == item.day.month {
                out[out.count - 1].items.append(item)
            } else {
                let newYear = item.day.year != (out.last?.year ?? today.year)
                out.append(Month(year: item.day.year, month: item.day.month, showsYear: newYear, items: [item]))
            }
        }
        return (out, more)
    }

    /// "today", "tomorrow", "in 5 days", "in 3 weeks", "in 4 months".
    public static func relative(_ day: LocalDay, today: LocalDay) -> String {
        let n = today.days(until: day)
        switch n {
        case ..<1: return "today"
        case 1: return "tomorrow"
        case 2..<14: return "in \(n) days"
        case 14..<60: return "in \(n / 7) weeks"
        default:
            let m = Int((Double(n) / 30.4).rounded())
            return m == 1 ? "in a month" : "in \(m) months"
        }
    }
}
