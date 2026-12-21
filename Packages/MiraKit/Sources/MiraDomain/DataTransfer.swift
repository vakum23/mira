import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

extension Commands {
    /// Imports plain text, one line per thing (a Nebula export, a notes file, a CSV's first column).
    /// Each line is read by the same rules as the notebook and waits in Inbox to be sorted.
    /// Only a CSV is cut at its first comma, and its header row is skipped: in a text file,
    /// "Call mom, ask about Sunday" stays whole (QA, Dec 19).
    public func importLines(_ text: String, csv: Bool = false) -> (count: Int, undo: Undo) {
        var rows = text.split(whereSeparator: \.isNewline).map(String.init)
        if csv, let first = rows.first?.lowercased(),
           ["title", "name", "task", "content", "type"].contains(where: { first.hasPrefix($0) || first.hasPrefix("\"" + $0) }) {
            rows.removeFirst()
        }
        let lines = rows
            .map { line -> String in
                var s = line
                if csv, s.contains(","), s.first != "\"" { s = String(s.split(separator: ",").first ?? "") }
                if csv, s.first == "\"", let end = s.dropFirst().firstIndex(of: "\"") { s = String(s[s.index(after: s.startIndex)..<end]) }
                return s.trimmingCharacters(in: CharacterSet(charactersIn: " \t\"-*•[]"))
            }
            .filter { !$0.isEmpty }
        let queries = Queries(context)
        let ctx = ParseContext(pageDay: today(), projects: queries.projects().map(\.title), habits: queries.habits().map(\.title))
        var made: [Entry] = []
        for line in lines {
            made.append(makeInboxLine(line, RuleParser.parse(line, context: ctx)))
        }
        try? context.save()
        return (made.count, Undo("Imported \(made.count)") { [self] in
            for e in made { context.delete(e) }
            try? context.save()
        })
    }

    /// A line waiting in Inbox, read by the same rules as the notebook. Not saved.
    func makeInboxLine(_ line: String, _ p: ParsedLine) -> Entry {
        let kind: EntryKind = p.kind == .event ? .event : p.kind == .note ? .note : .task
        let e = Entry(kind: kind, title: p.title.isEmpty ? line : p.title, day: p.day, startMinute: p.startMinute,
                      durationMinutes: p.durationMinutes, isAnytime: p.isAnytime, state: .inbox)
        e.suggestion = p.suggestionLabel(today: today())
        context.insert(e)
        return e
    }

    /// Deletes everything in the store. There is no Undo: Settings asks the user to type to confirm.
    /// Every kind of record in the schema the app runs on, so nothing new is ever missed
    /// (Dec 18 audit: what Mira learned and "Mira did" were left behind).
    public func deleteEverything() {
        for model in MiraSchemaCurrent.models { wipe(model) }
        try? context.save()
    }

    private func wipe<T: PersistentModel>(_ model: T.Type) {
        try? context.delete(model: model)
    }
}
