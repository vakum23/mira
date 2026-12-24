import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

/// The one write path. Every change the user makes goes through a command here,
/// and every command returns an `Undo` for the toast.
///
/// Features, notifications, widgets and App Intents all call these same commands,
/// so a task checked off from a nudge behaves exactly like one checked off on Today.
@MainActor
public final class Commands {
    public let context: ModelContext
    /// A context doesn't keep its container alive. Holding it here means work that outlives
    /// the caller (an Undo, a replan after a nudge) never touches a store that's gone.
    private let container: ModelContainer
    /// Today's date. Injected so tests and previews can pin "today" to Thu Dec 17.
    public var today: () -> LocalDay
    /// The minute of the day now. Injected beside `today` so a guess like "Sat 2 PM" read on a
    /// Saturday afternoon knows whether 2 PM has passed.
    public var minuteNow: () -> Int = {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// Entries removed by Empty Trash, waiting for the toast to close before they're gone for good.
    private var pendingPurge: [Entry] = []
    /// Everything Empty Trash will delete for good when its toast closes.
    var pendingPurgeModels: [any PersistentModel] = []

    public init(context: ModelContext, today: @escaping () -> LocalDay = { LocalDay.today() }) {
        self.context = context
        self.container = context.container
        self.today = today
    }

    private func save() {
        try? context.save()
    }

    // MARK: Entries

    /// Creates an entry from the Add sheet or the editor.
    @discardableResult
    public func add(_ draft: EntryDraft) throws -> (Entry, Undo) {
        let entry = try makeEntry(draft)
        save()
        // What and where, not just "Added" (build 14, 5.62).
        let message = entry.state == .inbox ? "Kept in Inbox" : AddedWords.message(for: entry, today: today())
        return (entry, Undo(message) { [self] in
            self.context.delete(entry)
            self.save()
        })
    }

    /// Saves the editor's changes. For a repeating entry the user picks a scope:
    /// "this day only" stores an override for `day`, "every time" changes the series.
    public func save(_ entry: Entry, draft: EntryDraft, scope: RepeatScope = .everyTime, day: LocalDay? = nil) throws -> Undo {
        try save(entry, draft: draft, scope: scope, day: day, learning: true)
    }

    /// `learning`: when she corrects how a line Mira read was filed (what it is, its project or
    /// topic), Mira remembers, so the next line like it files that way. Retyping doesn't teach.
    func save(_ entry: Entry, draft: EntryDraft, scope: RepeatScope = .everyTime, day: LocalDay? = nil,
              learning: Bool) throws -> Undo {
        guard let title = draft.validTitle else { throw DomainError.emptyTitle }
        var d = draft
        d.title = title

        if entry.isRepeating, scope == .thisDayOnly, let day {
            let occ = occurrence(of: entry, on: day)
            let before = OccurrenceSnapshot(occ)
            occ.titleOverride = title == entry.title ? nil : title
            occ.startMinuteOverride = d.startMinute == entry.startMinute ? nil : d.startMinute
            occ.durationOverride = d.durationMinutes == entry.durationMinutes ? nil : d.durationMinutes
            if let newDay = d.day, newDay != day { occ.movedToDay = newDay }
            occ.updatedAt = Date()
            save()
            return Undo("Saved for this day") { [self] in
                before.apply(to: occ)
                self.save()
            }
        }

        // Opened on one day of a series and saved "every time": the series keeps its own start
        // unless the user picked another day.
        if entry.isRepeating, let day, d.day == day { d.day = entry.day }

        let before = EntryDraft(entry)
        let line = entry.sourceLine?.text ?? (entry.state == .inbox ? entry.title : nil)
        d.apply(to: entry)
        save()
        let saved = Undo("Saved") { [self] in
            before.apply(to: entry)
            self.save()
        }
        if learning, let line, let learned = learn(from: before, to: d, line: line) {
            return Undo.combined("Saved", [saved, learned])
        }
        return saved
    }

    /// Checks or unchecks an entry. For a repeating entry, only `day` changes.
    public func toggleDone(_ entry: Entry, on day: LocalDay? = nil) -> Undo {
        if entry.isRepeating {
            let occDay = day ?? today()
            let occ = occurrence(of: entry, on: occDay)
            let before = OccurrenceSnapshot(occ)
            let done = occ.status != .done
            occ.status = done ? .done : .open
            occ.doneAt = done ? Date() : nil
            save()
            return Undo(done ? "Done" : "Not done") { [self] in
                before.apply(to: occ)
                self.save()
            }
        }
        let before = (entry.status, entry.doneAt)
        let done = entry.status != .done
        entry.status = done ? .done : .open
        entry.doneAt = done ? Date() : nil
        entry.updatedAt = Date()
        save()
        return Undo(done ? "Done" : "Not done") { [self] in
            entry.status = before.0
            entry.doneAt = before.1
            self.save()
        }
    }

    /// True when `entry` is done on `day` (for a repeating entry, that day's occurrence; for a
    /// one-off, the entry itself).
    public func isDone(_ entry: Entry, on day: LocalDay? = nil) -> Bool {
        Queries(context).isDone(entry, on: day ?? today())
    }

    /// Marks an entry done: "I did gym", Siri's "mark done", a widget button. Never un-ticks:
    /// saying it again for something already done throws `alreadyDone`, so the caller can say
    /// "Already done today" and nothing changes.
    public func markDone(_ entry: Entry, on day: LocalDay? = nil) throws -> Undo {
        guard !isDone(entry, on: day) else { throw DomainError.alreadyDone }
        return toggleDone(entry, on: entry.isRepeating ? (day ?? today()) : nil)
    }

    /// Moves an entry to another day or to Anytime. Moving a repeating entry
    /// "this day only" moves just that occurrence.
    public func move(_ entry: Entry, to target: MoveTarget, scope: RepeatScope = .everyTime, from day: LocalDay? = nil) -> Undo {
        let message: String
        switch target {
        case .anytime: message = "Moved to Anytime"
        case .day(let d, _, _):
            // "Moved to today" when it comes to today; otherwise the toast names what moved.
            let words = Labels.dayInSentence(d, today: today())
            message = d == today() ? "Moved to today" : "\(entry.title) · moved to \(words)"
        }

        if entry.isRepeating, scope == .thisDayOnly, let day {
            let occ = occurrence(of: entry, on: day)
            let before = OccurrenceSnapshot(occ)
            switch target {
            case .anytime:
                occ.isSkipped = true
            case let .day(d, start, duration):
                occ.movedToDay = d == day ? nil : d
                if let start { occ.startMinuteOverride = start }
                if let duration { occ.durationOverride = duration }
            }
            occ.updatedAt = Date()
            save()
            return Undo(message) { [self] in
                before.apply(to: occ)
                self.save()
            }
        }

        let before = EntryDraft(entry)
        var d = before
        switch target {
        case .anytime:
            d.isAnytime = true
            d.day = nil
            d.startMinute = nil
        case let .day(day, start, duration):
            d.isAnytime = false
            d.day = day
            if let start { d.startMinute = start }
            if let duration { d.durationMinutes = duration }
        }
        if d.state == .inbox { d.state = .filed }
        d.apply(to: entry)
        // A task carried forward to a later day remembers where it came from.
        var mark: MiraAction?
        if entry.kind == .task, let from = before.day, let to = d.day, from < to {
            mark = record(.carried, what: entry.title, why: "", target: entry.id)
            mark?.tagsBefore = [from.iso, to.iso]
        }
        save()
        return Undo(message) { [self] in
            before.apply(to: entry)
            if let mark { self.context.delete(mark) }
            self.save()
        }
    }

    /// Delete, as every task menu says it (build 13, 1.5): the task goes to Trash, with Undo. On
    /// one day of a repeating task it is "Skip this time": only that day goes, the series stays.
    public func delete(_ entry: Entry, on day: LocalDay?) -> Undo {
        guard entry.isRepeating, let day else { return delete(entry) }
        let occ = occurrence(of: entry, on: day)
        let before = OccurrenceSnapshot(occ)
        occ.isSkipped = true
        occ.updatedAt = Date()
        save()
        return Undo("Skipped \(entry.title) this time") { [self] in
            before.apply(to: occ)
            self.save()
        }
    }

    /// The word a task menu shows for `delete(_:on:)`: "Skip this time" on one day of a
    /// repeating task, "Delete" otherwise.
    public nonisolated static func deleteWord(repeating: Bool, onADay: Bool) -> String {
        repeating && onADay ? "Skip this time" : "Delete"
    }

    /// The old "Let go" (before build 13): the item leaves every list but isn't deleted. No screen
    /// offers it any more; it stays so tasks already let go keep their state, and Mira files that
    /// carry it still import. For a repeating entry, only `day`.
    public func letGo(_ entry: Entry, on day: LocalDay? = nil) -> Undo {
        if entry.isRepeating, let day {
            let occ = occurrence(of: entry, on: day)
            let before = OccurrenceSnapshot(occ)
            occ.status = .letGo
            save()
            return Undo("Let go of \(entry.title)") { [self] in
                before.apply(to: occ)
                self.save()
            }
        }
        let before = entry.status
        entry.status = .letGo
        entry.updatedAt = Date()
        save()
        return Undo("Let go of \(entry.title)") { [self] in
            entry.status = before
            self.save()
        }
    }

    /// Where a filed thing went, for the toast: "Anytime", "Fri", "social club", "Ideas".
    public func place(of entry: Entry) -> String {
        if let p = entry.project { return p.title }
        if entry.isAnytime { return "Anytime" }
        if let d = entry.day { return Labels.dayInSentence(d, today: today()) }
        if let t = entry.topic { return t }
        return entry.kind == .note ? "Notes" : "Anytime"
    }

    /// Files an Inbox entry as it stands, in plain words: "Filed for Fri", "Filed to Anytime",
    /// "Filed as a note". It counts in "Filed today"; Undo takes it out again.
    public func file(_ entry: Entry) -> Undo {
        let suggestion = entry.suggestion
        entry.state = .filed
        entry.suggestion = nil
        let message = filedMessage(entry)
        let mark = record(.sorted, what: entry.title, why: filedTo(entry), target: entry.id)
        save()
        return Undo(message) { [self] in
            entry.state = .inbox
            entry.suggestion = suggestion
            mark.undoneAt = Date()
            self.save()
        }
    }

    /// "Filed for tomorrow", "Filed for Sat at 3 PM", "Filed to Anytime", "Filed to social club",
    /// "Filed as a note", "Filed as a note in Ideas".
    func filedMessage(_ entry: Entry) -> String {
        let place = place(of: entry)
        if entry.kind == .note { return place == "Notes" ? "Filed as a note" : "Filed as a note in \(place)" }
        if entry.project != nil || entry.isAnytime || entry.day == nil { return "Filed to \(place)" }
        return "Filed for \(place)" + (entry.startMinute.map { " at \(Labels.time(minute: $0))" } ?? "")
    }

    /// Replaces an Inbox line's words (an illegible line typed out, say), reads them again
    /// with the rules, and files the result. One Undo puts the line back as it was.
    public func retype(_ entry: Entry, as text: String) throws -> Undo {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw DomainError.emptyTitle }
        let queries = Queries(context)
        let people = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        let pageDay = entry.sourceLine?.page?.day ?? today()
        let p = RuleParser.parse(trimmed, context: ParseContext(
            pageDay: pageDay, people: people.map(\.name),
            projects: queries.projects().map(\.title), habits: queries.habits().map(\.title)))
        var d = EntryDraft(entry)
        switch p.kind {
        case .event: d.kind = .event
        case .note: d.kind = .note
        default: d.kind = .task
        }
        d.title = p.title.isEmpty ? trimmed : p.title
        d.body = p.detail ?? d.body
        d.day = p.day
        d.startMinute = p.startMinute
        d.durationMinutes = p.durationMinutes ?? (p.startMinute == nil ? nil : 60)
        d.isAnytime = p.isAnytime && d.kind != .note
        d.repeatRule = p.repeatRule
        d.topic = p.topic
        if let name = p.project { d.project = queries.projects().first { $0.title == name } }
        d.people = people.named(p.people)
        let edit = try save(entry, draft: d, learning: false)
        let filed = file(entry)
        return Undo.combined("Filed “\(entry.title)” to \(place(of: entry))", [edit, filed])
    }

    /// Files every Inbox entry at once, with one Undo.
    public func fileAll(_ entries: [Entry]) -> Undo {
        // Each line as its guess says, as Accept on its card does.
        let parts = entries.map { accept($0) }
        return Undo.combined("Filed \(entries.count)", parts)
    }

    /// Takes one day out of a repeating item; the rest of the series stays.
    public func deleteOccurrence(_ entry: Entry, on day: LocalDay) -> Undo {
        let occ = occurrence(of: entry, on: day)
        let before = OccurrenceSnapshot(occ)
        occ.isSkipped = true
        occ.updatedAt = Date()
        save()
        return Undo("Removed from this day") { [self] in
            before.apply(to: occ)
            self.save()
        }
    }

    /// Moves an entry to Trash. The caller confirms first when the user asked to delete.
    public func delete(_ entry: Entry) -> Undo {
        entry.deletedAt = Date()
        save()
        return Undo(DeletedToast.words(entry.title)) { [self] in
            entry.deletedAt = nil
            self.save()
        }
    }

    public func restore(_ entry: Entry) -> Undo {
        let before = entry.deletedAt
        entry.deletedAt = nil
        save()
        return Undo("Restored \(entry.title)") { [self] in
            entry.deletedAt = before
            self.save()
        }
    }

    /// Empties Trash after the user confirms. The entries vanish from Trash at once,
    /// but are only deleted for good when the toast closes, so Undo still works.
    public func emptyTrash() -> Undo {
        let items = Queries(context).trash()
        pendingPurge.append(contentsOf: items)
        for e in items { e.isPurging = true }
        return Undo("Emptied \(items.count) from Trash") { [self] in
            for e in items { e.isPurging = false }
            self.pendingPurge.removeAll { p in items.contains { $0 === p } }
        }
    }

    /// Called when the Empty Trash toast closes without Undo.
    public func commitPendingPurge() {
        for e in pendingPurge { context.delete(e) }
        pendingPurge.removeAll()
        // A collection going for good never takes with it a thing a live tracker follows: that
        // thing is lifted out first, so the cascade leaves it and the tracker keeps its item.
        let followed = Set(Queries(context).trackers().compactMap(\.itemID))
        var lifted = false
        for case let c as LibraryCollection in pendingPurgeModels {
            for i in c.items ?? [] where followed.contains(i.id) { i.collection = nil; lifted = true }
            c.items?.removeAll { followed.contains($0.id) }
        }
        if lifted { save() }
        for m in pendingPurgeModels { context.delete(m) }
        Purging.ids.subtract(pendingPurgeModels.map(\.persistentModelID))
        pendingPurgeModels.removeAll()
        save()
    }

    // MARK: Projects

    public func addProject(title: String, why: String = "", deadline: LocalDay? = nil,
                           deadlineKind: DeadlineKind? = nil, area: Area? = nil) throws -> (Project, Undo) {
        let p = try makeProject(title: title, why: why, deadline: deadline, deadlineKind: deadlineKind, area: area)
        save()
        return (p, Undo("Project added") { [self] in
            self.context.delete(p)
            self.save()
        })
    }

    /// A new area, or the one she already has by that name (case ignored).
    public func addArea(_ name: String) -> (Area, Undo)? {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        let q = Queries(context)
        if let same = q.areas().first(where: { $0.name.lowercased() == t.lowercased() }) {
            return (same, Undo("Area kept") {})
        }
        guard let a = makeArea(t) else { return nil }
        save()
        return (a, Undo("Area added") { [self] in
            self.context.delete(a)
            self.save()
        })
    }

    /// Changes a project's fields through a closure and returns an Undo that restores them.
    public func update(_ project: Project, _ change: (Project) -> Void) -> Undo {
        let before = ProjectSnapshot(project)
        change(project)
        if project.title.trimmingCharacters(in: .whitespaces).isEmpty { project.title = before.title }
        // The day it was finished is kept, and cleared when it's picked back up.
        if project.status == .done { if project.finishedAt == nil { project.finishedAt = Date() } } else { project.finishedAt = nil }
        project.updatedAt = Date()
        save()
        return Undo("Saved") { [self] in
            before.apply(to: project)
            self.save()
        }
    }

    public func addMilestone(_ title: String, to project: Project, day: LocalDay? = nil) throws -> (Milestone, Undo) {
        let m = try makeMilestone(title, to: project, day: day)
        save()
        return (m, Undo("Milestone added") { [self] in
            self.context.delete(m)
            self.save()
        })
    }

    // MARK: Habits

    /// Logs a check (or an amount) for `day`. Checking a done check-habit again unchecks it.
    public func log(_ habit: Habit, on day: LocalDay, value: Double? = nil) -> Undo {
        let existing = (habit.logs ?? []).filter { $0.dayISO == day.iso && $0.deletedAt == nil }
        if value == nil, !habit.rhythm.isAmount, !existing.isEmpty {
            for l in existing { l.deletedAt = Date() }
            save()
            return Undo("Not done") { [self] in
                for l in existing { l.deletedAt = nil }
                self.save()
            }
        }
        let log = HabitLog(day: day, value: value ?? 1, habit: habit)
        context.insert(log)
        save()
        return Undo("Logged") { [self] in
            self.context.delete(log)
            self.save()
        }
    }

    /// A tap on a habit, the same on Today, the widgets, Siri and the Watch: a habit Mira reads
    /// (Apple Health) takes no tap and gives nil; an amount habit adds its quick step; the rest
    /// tick, and a second tap unticks.
    public func tap(_ habit: Habit, on day: LocalDay) -> Undo? {
        guard habit.source == .manual else { return nil }
        if let step = habit.rhythm.quickStep { return log(habit, on: day, value: step) }
        return log(habit, on: day)
    }

    public func setPaused(_ habit: Habit, _ paused: Bool) -> Undo {
        habit.isPaused = paused
        save()
        return Undo(paused ? "Paused" : "Resumed") { [self] in
            habit.isPaused = !paused
            self.save()
        }
    }

    /// Archives a habit. Its history stays.
    public func archive(_ habit: Habit) -> Undo {
        habit.archivedAt = Date()
        save()
        return Undo("Archived") { [self] in
            habit.archivedAt = nil
            self.save()
        }
    }

    // MARK: Trackers

    public func log(_ tracker: Tracker, on day: LocalDay, value: Double, label: String? = nil) -> Undo {
        let log = TrackerLog(day: day, value: value, label: label, tracker: tracker)
        context.insert(log)
        save()
        return Undo("Logged") { [self] in
            self.context.delete(log)
            self.save()
        }
    }

    /// A daily check's answer: one a day. The answer already chosen changes nothing (nil);
    /// a different one replaces today's, with one Undo that brings the old one back.
    public func answer(_ tracker: Tracker, on day: LocalDay, value: Double, label: String? = nil) -> Undo? {
        let today = (tracker.logs ?? []).filter { $0.dayISO == day.iso && $0.deletedAt == nil }
        if let last = tracker.latest(on: day), last.value == value, last.label == label { return nil }
        let now = Date()
        for l in today { l.deletedAt = now }
        let log = TrackerLog(day: day, value: value, label: label, tracker: tracker)
        context.insert(log)
        save()
        return Undo(today.isEmpty ? "Logged" : "Changed") { [self] in
            self.context.delete(log)
            for l in today { l.deletedAt = nil }
            self.save()
        }
    }

    // MARK: List lines

    /// A new line written right under line `index` of a list (Return in the middle of a list,
    /// build 14, 5.26), or at the top for `index` -1. It comes in unticked, and every tick stays
    /// with its own line: the ticks after it move down with their lines. Undo puts the lines and
    /// ticks back as they were.
    public func insertLine(_ text: String, after index: Int, of list: MasterList) throws -> Undo {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        guard index >= -1, index < list.lines.count else { throw DomainError.notFound }
        let was = (lines: list.lines, ticks: list.lineDone)
        var lines = list.lines, ticks = list.ticks
        lines.insert(t, at: index + 1)
        ticks.insert(false, at: index + 1)
        list.lines = lines
        list.lineDone = ticks
        save()
        return Undo("Added") { [self] in
            list.lines = was.lines
            list.lineDone = was.ticks
            self.save()
        }
    }

    // MARK: Helpers

    /// The override record for one day of a repeating entry, made on first use.
    func occurrence(of entry: Entry, on day: LocalDay) -> Occurrence {
        if let existing = entry.occurrence(on: day) { return existing }
        let occ = Occurrence(day: day, entry: entry)
        context.insert(occ)
        return occ
    }
}

/// Everything on an occurrence, for Undo.
@MainActor
struct OccurrenceSnapshot {
    let status: EntryStatus, doneAt: Date?, isSkipped: Bool
    let title: String?, start: Int?, duration: Int?, movedTo: String?

    init(_ o: Occurrence) {
        status = o.status; doneAt = o.doneAt; isSkipped = o.isSkipped
        title = o.titleOverride; start = o.startMinuteOverride; duration = o.durationOverride
        movedTo = o.movedToDayISO
    }

    func apply(to o: Occurrence) {
        o.status = status; o.doneAt = doneAt; o.isSkipped = isSkipped
        o.titleOverride = title; o.startMinuteOverride = start; o.durationOverride = duration
        o.movedToDayISO = movedTo
        o.updatedAt = Date()
    }
}

/// Everything editable on a project, for Undo.
@MainActor
struct ProjectSnapshot {
    let title: String, why: String, doneMeans: String
    let deadline: String?, deadlineKind: String?, status: String, isFocus: Bool
    let links: [String], area: Area?, finishedAt: Date?

    init(_ p: Project) {
        title = p.title; why = p.why; doneMeans = p.doneMeans
        deadline = p.deadlineISO; deadlineKind = p.deadlineKindRaw; status = p.statusRaw
        isFocus = p.isFocus; links = p.links; area = p.area; finishedAt = p.finishedAt
    }

    func apply(to p: Project) {
        p.title = title; p.why = why; p.doneMeans = doneMeans
        p.deadlineISO = deadline; p.deadlineKindRaw = deadlineKind; p.statusRaw = status
        p.isFocus = isFocus; p.links = links; p.area = area; p.finishedAt = finishedAt
        p.updatedAt = Date()
    }
}
