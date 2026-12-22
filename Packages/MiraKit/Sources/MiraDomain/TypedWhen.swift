import Foundation
import MiraCore
import MiraModel
import MiraParse

/// The one date-and-time reader for every add form: Quick Add, Parse, the editor's Add (a
/// person's "+ Task", a project's "+"), a day's add line and a project's add line. It reads the
/// title with the same rules as the notebook, takes the day, time, length and repeat it names, and
/// the words it used leave the title: "send photos tomorrow" is "send photos", tomorrow.
public enum TypedWhen {
    /// `draft` with the day and time its title names. `dayPicked` is true when she set the day
    /// herself in the form: her pick wins, and only the time is taken from the words. A title
    /// with no day or time words comes back as it was.
    public static func read(_ draft: EntryDraft, context: ParseContext, dayPicked: Bool = false) -> EntryDraft {
        let words = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty, draft.kind != .note else { return draft }
        let p = RuleParser.parse(words, context: context)
        guard p.kind == .task || p.kind == .event || p.kind == .note,
              p.day != nil || p.startMinute != nil || p.repeatRule != nil,
              !p.title.isEmpty, p.title.count < words.count else { return draft }
        var d = draft
        d.title = p.title
        if !dayPicked, let day = p.day {
            d.day = day
            d.isAnytime = false
        }
        if let start = p.startMinute, d.day != nil {
            d.startMinute = start
            d.isAnytime = false
            if let length = p.durationMinutes { d.durationMinutes = length }
        }
        if let rule = p.repeatRule, d.repeatRule == nil {
            d.repeatRule = rule
            if d.day == nil { d.day = context.pageDay; d.isAnytime = false }
        }
        return d
    }
}

extension Queries {
    /// `TypedWhen.read` with her people, projects and habits, read against `today`.
    public func readWhen(_ draft: EntryDraft, today: LocalDay, dayPicked: Bool = false) -> EntryDraft {
        TypedWhen.read(draft, context: parseContext(day: today), dayPicked: dayPicked)
    }
}
