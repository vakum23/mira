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
        public var title: String, statuses: [String], items: [String]
    }
    public var exportedAt: Date
    public var items: [Item]
    public var projects: [ProjectOut]
    public var habits: [HabitOut]
    public var people: [PersonOut]
    public var collections: [CollectionOut]
    public var lists: [String: [String]]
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
                MiraExport.CollectionOut(title: c.title, statuses: c.statuses, items: items(in: c).map(\.title))
            },
            lists: Dictionary(masterLists().map { ($0.title, $0.lines) }, uniquingKeysWith: { a, _ in a }))
    }
}

extension Commands {
    /// Imports plain text, one line per thing (a Nebula export, a notes file, a CSV's first column).
    /// Each line is read by the same rules as the notebook and waits in Inbox to be sorted.
    public func importLines(_ text: String) -> (count: Int, undo: Undo) {
        let lines = text.split(whereSeparator: \.isNewline)
            .map { line -> String in
                var s = String(line)
                if s.contains(","), s.first != "\"" { s = String(s.split(separator: ",").first ?? "") }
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
    public func deleteEverything() {
        try? context.delete(model: Entry.self)
        try? context.delete(model: Occurrence.self)
        try? context.delete(model: Project.self)
        try? context.delete(model: Milestone.self)
        try? context.delete(model: Area.self)
        try? context.delete(model: Habit.self)
        try? context.delete(model: HabitLog.self)
        try? context.delete(model: Routine.self)
        try? context.delete(model: DayRecord.self)
        try? context.delete(model: MasterList.self)
        try? context.delete(model: CalendarLink.self)
        try? context.delete(model: Tracker.self)
        try? context.delete(model: TrackerLog.self)
        try? context.delete(model: Person.self)
        try? context.delete(model: LibraryCollection.self)
        try? context.delete(model: CollectionItem.self)
        try? context.delete(model: Page.self)
        try? context.delete(model: CaptureLine.self)
        try? context.save()
    }
}
