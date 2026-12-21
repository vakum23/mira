import Foundation
import MiraCore
import MiraModel

extension Queries {
    /// Search's Dates group: each person's next birthday, project deadlines and dated milestones,
    /// and the days her countdowns run to. Kept apart from `searchDocs()`, so Ask doesn't list a
    /// person or a project twice.
    public func dateDocs(today: LocalDay) -> [SearchDoc] {
        var docs: [SearchDoc] = []
        for p in people(today: today) {
            guard let day = p.birthday?.next(onOrAfter: today) else { continue }
            docs.append(SearchDoc(id: "b:\(p.id.uuidString)", kind: .date, title: "\(p.name)’s birthday",
                                  body: Self.dateWords(day) + " birthdays", day: day, sub: "birthday"))
        }
        for d in deadlines(in: today.adding(days: -366)...today.adding(days: 3660)) {
            docs.append(SearchDoc(id: "x:\(d.project.id.uuidString)#\(d.milestone?.id.uuidString ?? "")", kind: .date, title: d.title,
                                  body: Self.dateWords(d.day) + " deadlines due \(d.project.title)", day: d.day,
                                  sub: d.milestone == nil ? "deadline" : "deadline · \(d.project.title)"))
        }
        for t in trackers() where t.config.resolvedMode == .number && t.config.number == .until {
            guard let day = t.config.day ?? t.targetDay else { continue }
            docs.append(SearchDoc(id: "n:\(t.id.uuidString)", kind: .date, title: t.name,
                                  body: Self.dateWords(day) + " countdowns", day: day, sub: "countdown"))
        }
        return docs
    }

    /// The day itself, when a date is all that was typed ("friday", "dec 24"), to open in Calendar.
    public func dayDoc(for query: String, today: LocalDay) -> SearchDoc? {
        guard let day = Search.onlyDay(in: query, today: today, weekStart: weekStart) else { return nil }
        return SearchDoc(id: "d:\(day.iso)", kind: .date, title: Self.longDay(day),
                         day: day, sub: "open the day")
    }

    /// "Thursday, December 24".
    private static func longDay(_ d: LocalDay) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "EEEE, MMMM d"
        return f.string(from: d.date())
    }

    /// "January Jan 9", so "jan" finds what falls in January.
    private static func dateWords(_ d: LocalDay) -> String {
        "\(Labels.monthName(d.month)) \(Labels.shortMonthName(d.month)) \(d.day)"
    }
}
