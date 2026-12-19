import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

/// A readable copy of everything, for Export. Plain JSON, so it opens anywhere.
public struct MiraExport: Codable, Sendable {
    public struct Item: Codable, Sendable {
        public var kind: String
        public var title: String
        public var body: String
        public var day: String?
        public var start: String?
        public var durationMinutes: Int?
        public var anytime: Bool
        public var status: String
        public var repeats: String?
        public var topic: String?
        public var project: String?
        public var people: [String]
    }
    public struct ProjectOut: Codable, Sendable {
        public var title: String, why: String, status: String, deadline: String?, milestones: [String]
    }
    public struct HabitOut: Codable, Sendable {
        public var title: String, rhythm: String, daysDone: [String]
    }
    public struct PersonOut: Codable, Sendable {
        public var name: String, about: String, birthday: String?
    }
    public struct CollectionOut: Codable, Sendable {
        public var title: String, tags: [String], items: [ThingOut]
    }
    /// A book, film or anything in a collection, with what she wrote about it.
    public struct ThingOut: Codable, Sendable {
        public var title: String, creator: String?, type: String, tags: [String], rating: Int?, note: String?
        public var started: String?, finished: String?, year: Int?, link: String?
    }
    public struct TrackerOut: Codable, Sendable {
        public struct LogOut: Codable, Sendable { public var day: String, value: Double, label: String?, note: String? }
        public var name: String, kind: String, unit: String?, goal: Double?, thing: String?, logs: [LogOut]
    }
    /// A notebook page: what Mira read from it, any typed words, and the handwriting itself
    /// (PencilKit drawing data, base64 in the file), so the page can be brought back.
    public struct PageOut: Codable, Sendable {
        public var day: String, paper: String, typed: String?, lines: [String], drawing: Data?
    }
    public var exportedAt: Date
    public var items: [Item]
    public var projects: [ProjectOut]
    public var habits: [HabitOut]
    public var people: [PersonOut]
    public var collections: [CollectionOut]
    public var lists: [String: [String]]
    public var trackers: [TrackerOut]
    public var pages: [PageOut]
}

extension Queries {
    public func export(today: LocalDay) -> MiraExport {
        let entries = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        let people = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        return MiraExport(
            exportedAt: Date(),
            items: entries.map { e in
                MiraExport.Item(kind: e.kind.rawValue, title: e.title, body: e.body, day: e.day?.iso,
                                start: e.startMinute.map { Labels.time(minute: $0) }, durationMinutes: e.durationMinutes,
                                anytime: e.isAnytime, status: e.status.rawValue,
                                repeats: e.isRepeating ? Labels.repeatRule(e.repeatRule, today: today) : nil,
                                topic: e.topic, project: e.project?.title, people: (e.people ?? []).map(\.name))
            },
            projects: projects().map { p in
                MiraExport.ProjectOut(title: p.title, why: p.why, status: p.status.rawValue, deadline: p.deadline?.iso,
                                      milestones: p.orderedMilestones.map(\.title))
            },
            habits: habits(includeArchived: true).map { h in
                MiraExport.HabitOut(title: h.title, rhythm: h.rhythm.label(unit: h.unit),
                                    daysDone: h.valuesByDay.filter { $0.value > 0 }.keys.sorted().map(\.iso))
            },
            people: people.map { MiraExport.PersonOut(name: $0.name, about: $0.about, birthday: $0.birthday.map { "\($0.month)-\($0.day)" }) },
            collections: collections().map { c in
                MiraExport.CollectionOut(title: c.title, tags: c.tags, items: items(in: c).map { i in
                    MiraExport.ThingOut(title: i.title, creator: i.creator, type: i.itemType.rawValue, tags: i.tags, rating: i.rating,
                                        note: i.note.isEmpty ? nil : i.note,
                                        started: i.startedAt.map { LocalDay($0).iso }, finished: i.finishedAt.map { LocalDay($0).iso },
                                        year: i.year, link: i.link)
                })
            },
            lists: Dictionary(masterLists().map { ($0.title, $0.lines) }, uniquingKeysWith: { a, _ in a }),
            trackers: trackers().map { t in
                MiraExport.TrackerOut(name: t.name, kind: t.kind.rawValue, unit: t.unit, goal: t.goal,
                                      thing: item(of: t)?.title ?? t.config.copy?.title,
                                      logs: (t.logs ?? []).filter { $0.deletedAt == nil }.sorted { $0.dayISO < $1.dayISO }
                                        .map { .init(day: $0.dayISO, value: $0.value, label: $0.label, note: $0.note) })
            },
            pages: pages().map { p in
                MiraExport.PageOut(day: p.dayISO, paper: p.paper, typed: p.typedText,
                                   lines: (p.lines ?? []).filter { $0.bounds?.erasedAt == nil }.sorted { $0.order < $1.order }.map { $0.text }, drawing: p.drawing)
            })
    }
}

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
            let p = RuleParser.parse(line, context: ctx)
            let kind: EntryKind = p.kind == .event ? .event : p.kind == .note ? .note : .task
            let e = Entry(kind: kind, title: p.title.isEmpty ? line : p.title, day: p.day, startMinute: p.startMinute,
                          durationMinutes: p.durationMinutes, isAnytime: p.isAnytime, state: .inbox)
            e.suggestion = p.suggestionLabel(today: today())
            context.insert(e)
            made.append(e)
        }
        try? context.save()
        return (made.count, Undo("Imported \(made.count)") { [self] in
            for e in made { context.delete(e) }
            try? context.save()
        })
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
