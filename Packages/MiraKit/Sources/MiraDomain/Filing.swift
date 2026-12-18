import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

/// One line to file: what was read, and what the parser made of it.
public struct LineToFile: Sendable {
    public var parsed: ParsedLine
    public var bounds: LineBounds?
    /// How sure handwriting recognition was. 1 for typed text.
    public var legibility: Double

    public init(parsed: ParsedLine, bounds: LineBounds? = nil, legibility: Double = 1) {
        self.parsed = parsed
        self.bounds = bounds
        self.legibility = legibility
    }
}

/// What one Parse did, for the "Filed 6 · 1 in Inbox" chip.
public struct FileSummary: Equatable, Sendable {
    public var filed: Int
    public var inInbox: Int
    public var skipped: Int

    public var label: String {
        var parts = ["Filed \(filed)"]
        if inInbox > 0 { parts.append("\(inInbox) in Inbox") }
        return parts.joined(separator: " · ")
    }
}

extension Commands {
    /// Files a page's parsed lines in one go, with a single Undo for the whole parse.
    ///
    /// Confident lines become tasks, events, notes, habit checks or moods straight away and
    /// get a pencil mark on the page. Unsure lines wait in Inbox with Mira's guess as a chip.
    /// Lines already filed from this page are skipped, so Parse can run again safely.
    public func file(_ lines: [LineToFile], on page: Page, gate: Double = 0.7) -> (FileSummary, Undo) {
        var created: [any PersistentModel] = []
        var summary = FileSummary(filed: 0, inInbox: 0, skipped: 0)
        let before = page.parsedAt
        let existing = Set((page.lines ?? []).map { $0.text.lowercased() })
        var order = (page.lines ?? []).map(\.order).max() ?? -1
        let queries = Queries(context)
        let projects = queries.projects()
        let people = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        let today = page.day ?? self.today()

        for item in lines {
            let p = item.parsed
            guard !existing.contains(p.source.lowercased()) else {
                summary.skipped += 1
                continue
            }
            order += 1
            let capture = CaptureLine(text: p.source, order: order, confidence: item.legibility, page: page)
            capture.bounds = item.bounds
            context.insert(capture)
            created.append(capture)

            // Lines Vision couldn't read wait in Inbox for the user to type out.
            if item.legibility < Legibility.threshold {
                let e = Entry(kind: .task, title: p.source, state: .inbox)
                e.suggestion = "illegible"
                e.sourceLine = capture
                context.insert(e)
                created.append(e)
                capture.mark = "in Inbox"
                summary.inInbox += 1
                continue
            }

            switch p.kind {
            case .mood:
                if let tracker = queries.trackers().first(where: { $0.kind == .mood }) {
                    let log = TrackerLog(day: p.day ?? today, value: MoodScale.value(for: p.mood ?? ""), label: p.mood, tracker: tracker)
                    context.insert(log)
                    created.append(log)
                }
                capture.mark = "mood · \(p.mood ?? "")"
                summary.filed += 1

            case .habit:
                if let habit = queries.habits().first(where: { $0.title == p.habit }) {
                    let log = HabitLog(day: p.day ?? today, value: 1, habit: habit)
                    context.insert(log)
                    created.append(log)
                    let streak = queries.stats(for: habit, today: p.day ?? today).streak
                    capture.mark = "habit · day \(streak)"
                } else {
                    capture.mark = "habit"
                }
                summary.filed += 1

            case .task, .event, .note:
                let confident = p.confidence >= gate
                let kind: EntryKind = p.kind == .event ? .event : p.kind == .note ? .note : .task
                let e = Entry(kind: kind, title: p.title.isEmpty ? p.source : p.title, day: p.day,
                              startMinute: p.startMinute, durationMinutes: p.durationMinutes ?? (p.startMinute == nil ? nil : 60),
                              isAnytime: p.isAnytime && kind != .note, state: confident ? .filed : .inbox)
                e.body = p.detail ?? ""
                e.repeatRule = p.repeatRule
                e.topic = p.topic
                if p.isDone { e.status = .done; e.doneAt = Date() }
                e.project = projects.first { $0.title == p.project }
                e.people = people.filter { p.people.contains($0.name) }
                e.sourceLine = capture
                e.sortOrder = Date().timeIntervalSinceReferenceDate + Double(order)
                if !confident { e.suggestion = p.suggestionLabel(today: today) }
                context.insert(e)
                created.append(e)
                capture.mark = confident ? mark(for: p, today: today) : "in Inbox"
                if confident { summary.filed += 1 } else { summary.inInbox += 1 }
            }
        }

        page.parsedAt = Date()
        try? context.save()

        let undo = Undo(summary.label) { [weak self] in
            for model in created.reversed() { self?.context.delete(model) }
            page.parsedAt = before
            try? self?.context.save()
        }
        return (summary, undo)
    }

    /// Mira's pencil mark beside a filed line: "8:00 PM", "anytime", "note · Ideas".
    func mark(for p: ParsedLine, today: LocalDay) -> String {
        switch p.kind {
        case .note: return p.topic.map { "note · \($0)" } ?? (p.project.map { "note · \($0)" } ?? "note")
        case .mood: return "mood · \(p.mood ?? "")"
        case .habit: return "habit"
        case .task, .event:
            var parts: [String] = [p.kind == .event ? "event" : "task"]
            if let d = p.day, d != today { parts.append(Labels.day(d, today: today)) }
            if p.day == today && p.startMinute == nil { parts.append("today") }
            if let m = p.startMinute { parts.append(Labels.time(minute: m)) }
            if p.isAnytime { parts = ["anytime"] }
            if let project = p.project { parts.append(project) }
            return parts.joined(separator: " · ")
        }
    }
}

/// Maps a mood word to the 1 to 5 scale the mood tracker draws.
public enum MoodScale {
    public static func value(for word: String) -> Double {
        switch word {
        case "happy", "excited", "proud", "grateful", "energized": return 5
        case "calm", "content", "hopeful", "focused", "rested": return 4
        case "okay", "meh": return 3
        case "tired", "restless", "low", "sad", "lonely", "sick": return 2
        case "anxious", "stressed", "angry", "overwhelmed": return 1
        default: return 3
        }
    }
}

extension Queries {
    public func trackers() -> [Tracker] {
        (try? context.fetch(FetchDescriptor<Tracker>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
    }

    /// The notebook page for `day`, if one exists.
    public func page(on day: LocalDay) -> Page? {
        let iso = day.iso
        return (try? context.fetch(FetchDescriptor<Page>(predicate: #Predicate { $0.deletedAt == nil && $0.dayISO == iso })))?.first
    }

    /// Every page, newest first.
    public func pages() -> [Page] {
        (try? context.fetch(FetchDescriptor<Page>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.dayISO, order: .reverse)]))) ?? []
    }

    public func dayRecord(on day: LocalDay) -> DayRecord? {
        let iso = day.iso
        return (try? context.fetch(FetchDescriptor<DayRecord>(predicate: #Predicate { $0.dayISO == iso })))?.first
    }

    public func routines() -> [Routine] {
        (try? context.fetch(FetchDescriptor<Routine>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.timeMinute)]))) ?? []
    }
}

extension Page {
    public var day: LocalDay? { LocalDay(iso: dayISO) }
}

extension Commands {
    /// The notebook page for `day`, made on first use.
    public func page(for day: LocalDay) -> Page {
        if let p = Queries(context).page(on: day) { return p }
        let p = Page(day: day)
        context.insert(p)
        try? context.save()
        return p
    }

    /// Saves ink as the user writes. Ink has its own undo in the canvas, so no toast.
    public func setDrawing(_ data: Data, on page: Page) {
        guard page.drawing != data else { return }
        page.drawing = data
        page.updatedAt = Date()
        try? context.save()
    }

    /// Adds a typed line to the page, for iPhone, Mac and anyone without a Pencil.
    public func appendLine(_ text: String, to page: Page) -> Undo {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let before = page.typedText
        page.typedText = [before, t].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: "\n")
        page.updatedAt = Date()
        try? context.save()
        return Undo("Line added") { [weak self] in
            page.typedText = before
            try? self?.context.save()
        }
    }

    /// Moves a page to Trash. Its items stay unless `deleteItems` is true.
    public func delete(_ page: Page, deleteItems: Bool) -> Undo {
        let now = Date()
        page.deletedAt = now
        let items = deleteItems ? (page.lines ?? []).compactMap(\.entry).filter { $0.deletedAt == nil } : []
        for e in items { e.deletedAt = now }
        try? context.save()
        return Undo("Page deleted") { [weak self] in
            page.deletedAt = nil
            for e in items { e.deletedAt = nil }
            try? self?.context.save()
        }
    }
}

extension Page {
    /// True when the page changed after its last parse, which lights the amber dot on Parse.
    public var hasUnparsedChanges: Bool {
        guard drawing != nil || !(typedText ?? "").isEmpty else { return false }
        guard let parsedAt else { return true }
        return updatedAt > parsedAt
    }

    /// Typed lines, in order.
    public var typedLines: [String] {
        (typedText ?? "").split(separator: "\n").map(String.init).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }
}
