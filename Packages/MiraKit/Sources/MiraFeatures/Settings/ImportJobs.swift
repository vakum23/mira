import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// One import the review sheet runs: Nebula's backup or a Mira file. The sheet only knows this.
@MainActor
final class ImportJob {
    struct Row: Identifiable {
        let id: String
        let icon: MiraIcon
        let title: String
        let count: Int
        let detail: String
        let onByDefault: Bool
        /// Shown indented under another row (past events under Events), with its own switch.
        var under: String?
    }
    struct Landed { let icon: MiraIcon; let place: String; let what: String }
    /// Something the review tells her before she imports: a heading and its lines.
    struct Heads: Identifiable {
        let id: String
        let title: String
        let lines: [String]
    }

    enum Kind { case nebula, mira }
    let kind: Kind
    /// When the file was made, for "Backup from Dec 21, 9:40 AM".
    var madeAt: Date?
    var rows: [Row] = []
    /// What comes in whatever is switched on (Nebula's Inbox leftovers), by name.
    var always: [String] = []
    var alreadyIn: String?
    /// Things already in Mira that the import puts right (tasks back in Nebula's order), with
    /// the words for them. They count as something to import, so the same backup can run again.
    var repairs = 0
    var repairWords = ""
    /// What importing again fixes, as a sentence's middle: "gives 15 routines their steps and
    /// days back". The review always says it when there's a repair (5.13).
    var fixWords = ""
    /// The repair as the end of the import button: "fix 15 routines".
    var repairTail = ""
    var heads: [Heads] = []
    var steps: (Set<String>) -> [ImportStep] = { _ in [] }
    var filed: () -> Int = { 0 }
    var finish: () throws -> Undo = { Undo("") {} }
    var landed: () -> [Landed] = { [] }
    var inbox: () -> (count: Int, names: [String]) = { (0, []) }
    var covers: @MainActor (@escaping @MainActor (CoverJob) async -> String?) async -> Int = { _ in 0 }
    /// Kept after a save (Nebula's made ids, for "Remove what came from Nebula").
    var keep: (MiraSession) -> Void = { _ in }

    init(_ kind: Kind) { self.kind = kind }

    /// The import button's words. New things and a repair both: "Import 5 and fix 15 routines".
    /// Never calls a routine a task (5.13).
    func buttonWords(chosen: Int) -> String {
        if chosen == 0 { return "Turn something on to import" }
        let fresh = chosen - repairs
        if fresh <= 0 { return repairWords }
        if repairs == 0 { return fresh == 1 ? "Import 1 thing" : "Import \(fresh) things" }
        return "Import \(fresh) and \(repairTail)"
    }

    var allOn: Set<String> { Set(rows.filter(\.onByDefault).map(\.id)) }

    // MARK: Words

    var title: String { kind == .nebula ? "From Nebula" : "From a Mira file" }
    var allIn: String { kind == .nebula ? "Your Nebula is now in Mira." : "Your file is now in Mira." }
    var everythingIn: String {
        kind == .nebula ? "Everything in this backup is already in Mira from your last import." : "Everything in this file is already in Mira."
    }
    var tooBig: String {
        kind == .nebula ? "That file is too big for Mira to read. In Nebula, make a new backup and pick the .json file it saves."
            : "That file is too big for Mira to read."
    }

    nonisolated static func plural(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? "1 \(one)" : "\(n) \(many)" }

    /// The most Mira reads in one go.
    nonisolated static let largest = 300 * 1024 * 1024
}

// MARK: - Nebula

extension ImportJob {
    /// Nebula id → Mira id that older builds kept on this device. Read once, so what they
    /// imported counts as already in; records now carry their Nebula id themselves.
    static let legacyMapKey = "mira.nebulaImportMap"

    static func nebula(_ backup: NebulaBackup, madeAt: Date?, session: MiraSession) -> ImportJob {
        let legacy = (UserDefaults.standard.dictionary(forKey: legacyMapKey) as? [String: String]) ?? [:]
        let importer = NebulaImporter(backup: backup, commands: session.commands, today: session.today, legacyMap: legacy)
        let job = ImportJob(.nebula)
        job.madeAt = madeAt
        let counts = importer.counts()
        func row(_ g: NebulaGroup, under: String? = nil) -> Row {
            let title = g == .pastEvents ? "+" + plural(counts[g] ?? 0, "past event", "past events")
                : g == .chats ? "Old chats with Nebula" : g.label
            return Row(id: g.rawValue, icon: icon(g), title: title, count: counts[g] ?? 0,
                       detail: g == .pastEvents ? "Brought in as they were" : subtitle(g, importer), onByDefault: g.onByDefault, under: under)
        }
        for g in NebulaGroup.allCases where g != .pastEvents {
            job.rows.append(row(g))
            if g == .events { job.rows.append(row(.pastEvents, under: NebulaGroup.events.rawValue)) }
        }
        job.always = importer.inboxLeftovers
        let tasks = importer.tasksOutOfOrder, routines = importer.routinesOutOfStep
        job.repairs = tasks + routines
        let fixes = NebulaImporter.repairWords(tasks: tasks, routines: routines, archives: importer.stepHabitsToArchive)
        let fixRoutines = routines == 1 ? "1 routine" : "\(routines) routines"
        job.repairWords = routines == 0 ? NebulaImporter.reorderedWords(tasks)
            : tasks == 0 ? "Fix \(fixRoutines)" : "Fix \(fixRoutines) and put \(plural(tasks, "task", "tasks")) back in order"
        job.fixWords = fixes
        job.repairTail = routines == 0 ? "put \(plural(tasks, "task", "tasks")) back in order"
            : tasks == 0 ? "fix \(fixRoutines)" : "fix \(fixRoutines) and put \(plural(tasks, "task", "tasks")) back in order"
        if importer.everythingAlreadyIn {
            job.alreadyIn = job.repairs > 0
                ? "Everything in this backup is already in Mira. Importing it again only \(fixes)."
                : job.everythingIn
        }
        job.steps = { on in importer.steps(for: Set(on.compactMap(NebulaGroup.init(rawValue:)))).map { s in ImportStep(s.run) } }
        job.filed = { importer.summary.total + importer.summary.reordered }
        job.finish = { try importer.finish() }
        job.inbox = { (importer.summary.inbox, importer.backup.inboxCards.map(NebulaBackup.inboxTitle)) }
        job.covers = { lookup in await importer.fetchCovers(lookup) }
        job.keep = { session in
            // Kept so "Remove what came from Nebula" can tell these from her own (Q22).
            session.preferences.nebulaMade = (session.preferences.nebulaMade ?? []) + importer.madeIDs
        }
        // From a second import on, what came in is "new", and what was already there says so.
        let earlier = importer.alreadyInCount
        job.landed = {
            let s = importer.summary
            func n(_ g: NebulaGroup) -> Int { s.filed[g] ?? 0 }
            func plural(_ n: Int, _ one: String, _ many: String) -> String {
                ImportJob.plural(n, earlier > 0 ? "new " + one : one, earlier > 0 ? "new " + many : many)
            }
            var out: [Landed] = []
            if n(.areas) > 0 { out.append(Landed(icon: .spark, place: "Vision", what: plural(n(.areas), "area", "areas"))) }
            if n(.projects) > 0 {
                out.append(Landed(icon: .spark, place: "Projects", what: plural(n(.projects), "project", "projects")
                                  + (s.milestones > 0 ? ", " + plural(s.milestones, "milestone", "milestones") : "")))
            }
            let tasks = n(.openTasks) + n(.doneTasks)
            if tasks > 0 { out.append(Landed(icon: .check, place: "Tasks", what: plural(tasks, "task", "tasks") + (n(.doneTasks) > 0 ? ", \(n(.doneTasks)) of them done" : ""))) }
            let events = n(.events) + n(.pastEvents)
            if events > 0 { out.append(Landed(icon: .calendar, place: "Calendar", what: plural(events, "event", "events"))) }
            if n(.habits) + n(.routines) > 0 {
                var parts: [String] = []
                if n(.habits) > 0 { parts.append(plural(n(.habits), "habit", "habits") + (s.habitDays > 0 ? " with \(plural(s.habitDays, "done day", "done days"))" : "")) }
                if n(.routines) > 0 { parts.append(plural(n(.routines), "routine", "routines")) }
                out.append(Landed(icon: .loop, place: "Habits", what: parts.joined(separator: ", ")))
            }
            if n(.people) > 0 { out.append(Landed(icon: .person, place: "People", what: plural(n(.people), "person", "people"))) }
            if n(.lists) > 0 { out.append(Landed(icon: .text, place: "Lists", what: plural(n(.lists), "list", "lists"))) }
            if n(.collections) > 0 { out.append(Landed(icon: .book, place: "Collections", what: plural(n(.collections), "list or book", "lists and books"))) }
            if n(.trackers) > 0 { out.append(Landed(icon: .data, place: "Trackers", what: plural(n(.trackers), "tracker", "trackers") + (s.trackerLogs > 0 ? ", " + plural(s.trackerLogs, "log", "logs") : ""))) }
            if n(.notes) > 0 {
                out.append(Landed(icon: .notebook, place: "Notebook and notes", what: plural(n(.notes), "note", "notes") + (s.handwritten > 0 ? ", \(s.handwritten) handwritten" : "")))
            }
            if n(.chats) > 0 { out.append(Landed(icon: .globe, place: "Library notes", what: plural(n(.chats), "old chat", "old chats"))) }
            if s.reordered > 0 { out.append(Landed(icon: .check, place: "Order", what: NebulaImporter.reorderedWords(s.reordered))) }
            if s.routinesFixed > 0 { out.append(Landed(icon: .loop, place: "Routines", what: NebulaImporter.routinesFixedWords(s.routinesFixed))) }
            if earlier > 0 { out.append(Landed(icon: .check, place: "Already in Mira", what: Self.alreadyThereWords(earlier))) }
            return out
        }
        return job
    }

    /// The summary's line for what an earlier import already brought in.
    static func alreadyThereWords(_ n: Int) -> String {
        (n == 1 ? "1 thing" : "\(n) things") + " from your last import, left as they were"
    }

    static func icon(_ g: NebulaGroup) -> MiraIcon {
        switch g {
        case .areas, .projects: .spark
        case .openTasks, .doneTasks: .check
        case .events, .pastEvents: .calendar
        case .habits, .routines: .loop
        case .people: .person
        case .lists: .text
        case .collections: .book
        case .trackers: .data
        case .notes: .notebook
        case .chats: .globe
        }
    }

    /// The mock's subtitles carry the numbers that matter, read from the backup.
    static func subtitle(_ g: NebulaGroup, _ i: NebulaImporter) -> String {
        let b = i.backup
        switch g {
        case .projects:
            let n = (b.milestones ?? []).count
            return n == 0 ? g.destination : "With their \(plural(n, "milestone", "milestones"))"
        case .habits:
            let n = b.habitsNotSteps.reduce(0) { $0 + ($1.completedDates ?? []).count }
            return n == 0 ? g.destination : "With \(plural(n, "done day", "done days")), so streaks carry over"
        case .routines:
            let n = (b.routineSteps ?? []).count
            return n == 0 ? g.destination : "With their \(plural(n, "step", "steps"))"
        case .notes:
            let n = b.noteList.filter { !($0.drawingData ?? Data()).isEmpty }.count
            return n == 0 ? "Library notes" : "\(n) handwritten go to Notebook"
        case .people: return "With how often to check in"
        case .doneTasks: return "So your projects show what you’ve finished"
        case .chats: return "Mira starts fresh"
        default: return g.destination
        }
    }
}

// MARK: - Mira file

extension ImportJob {
    static func mira(_ reading: MiraReading, session: MiraSession) -> ImportJob {
        let importer = MiraFileImporter(reading, commands: session.commands, today: session.today)
        let file = reading.file
        let job = ImportJob(.mira)
        job.madeAt = file.exported?.date
        let counts = importer.counts()
        let done = file.tasks.filter { $0.done == true }.count
        let handwritten = file.pages.filter { !($0.drawing ?? Data()).isEmpty }.count
        let logs = file.habits.reduce(0) { $0 + $1.log.count }
        let trackerLogs = file.trackers.reduce(0) { $0 + $1.log.count }
        let milestones = file.projects.reduce(0) { $0 + $1.milestones.count }
        let things = file.collections.reduce(0) { $0 + $1.items.count }
        func row(_ g: MiraGroup, _ icon: MiraIcon, _ title: String, _ detail: String) -> Row {
            Row(id: g.rawValue, icon: icon, title: title, count: counts[g] ?? 0, detail: detail, onByDefault: true)
        }
        job.rows = [
            row(.areas, .spark, "Areas", "Vision › Areas"),
            row(.projects, .spark, "Projects", milestones == 0 ? "Vision › Projects" : "With their \(plural(milestones, "milestone", "milestones"))"),
            row(.tasks, .check, "Tasks", done == 0 ? "Today, Calendar and Anytime"
                : done == 1 ? "1 of them is done, for your history" : "\(done) of them are done, for your history"),
            row(.events, .calendar, "Events", "Calendar"),
            row(.habits, .loop, "Habits", logs == 0 ? "Vision › Habits" : "With \(plural(logs, "logged day", "logged days")), so streaks carry over"),
            row(.routines, .loop, "Routines", "Habits › Routines"),
            row(.people, .person, "People", "Library › People"),
            row(.lists, .text, "Lists", "Library › Collections"),
            row(.collections, .book, "Collections", things == 0 ? "Library › Collections" : "With \(plural(things, "thing", "things")) in them"),
            row(.trackers, .data, "Trackers", trackerLogs == 0 ? "Today › Trackers" : "With \(plural(trackerLogs, "log", "logs"))"),
            row(.inbox, .inbox, "Inbox", "Waiting for you to sort"),
            row(.notes, .notebook, "Notes", "Library › Notes"),
            row(.pages, .notebook, "Notebook pages", handwritten == 0 ? "Notebook" : "\(plural(handwritten, "page", "pages")) with handwriting"),
            row(.days, .sun, "Days", "Your intentions and Close out notes"),
            row(.calendars, .calendar, "Calendars", "Which of this device's calendars show"),
            row(.learned, .spark, "What Mira learned", "How you like things filed, and what Mira did"),
        ]
        if importer.everythingAlreadyIn { job.alreadyIn = job.everythingIn }
        func lines(_ notes: [MiraNote]) -> [String] { notes.map(\.words) }
        var heads: [Heads] = []
        if !importer.unreadable.isEmpty { heads.append(Heads(id: "unreadable", title: "Left out, because Mira can't read them", lines: lines(importer.unreadable))) }
        if !importer.changed.isEmpty { heads.append(Heads(id: "changed", title: "Coming in a little differently", lines: lines(importer.changed))) }
        if !importer.unknown.isEmpty {
            heads.append(Heads(id: "unknown", title: "Mira doesn't know these, so they're left out", lines: lines(importer.unknown)))
        }
        job.heads = heads
        job.steps = { on in importer.steps(for: Set(on.compactMap(MiraGroup.init(rawValue:)))) }
        job.filed = { importer.summary.total }
        job.finish = { try importer.finish() }
        job.inbox = { (importer.summary.filed[.inbox] ?? 0, []) }
        job.covers = { lookup in await session.commands.fetchCovers(importer.coverJobs, lookup) }
        job.landed = {
            let s = importer.summary
            func n(_ g: MiraGroup) -> Int { s.filed[g] ?? 0 }
            var out: [Landed] = []
            if n(.areas) > 0 { out.append(Landed(icon: .spark, place: "Vision", what: plural(n(.areas), "area", "areas"))) }
            if n(.projects) > 0 {
                out.append(Landed(icon: .spark, place: "Projects", what: plural(n(.projects), "project", "projects")
                                  + (s.milestones > 0 ? ", " + plural(s.milestones, "milestone", "milestones") : "")))
            }
            if n(.tasks) > 0 { out.append(Landed(icon: .check, place: "Tasks", what: plural(n(.tasks), "task", "tasks") + (s.doneTasks > 0 ? ", \(s.doneTasks) of them done" : ""))) }
            if n(.events) > 0 { out.append(Landed(icon: .calendar, place: "Calendar", what: plural(n(.events), "event", "events"))) }
            if n(.habits) + n(.routines) > 0 {
                var parts: [String] = []
                if n(.habits) > 0 { parts.append(plural(n(.habits), "habit", "habits") + (s.habitDays > 0 ? " with \(plural(s.habitDays, "logged day", "logged days"))" : "")) }
                if n(.routines) > 0 { parts.append(plural(n(.routines), "routine", "routines")) }
                out.append(Landed(icon: .loop, place: "Habits", what: parts.joined(separator: ", ")))
            }
            if n(.people) > 0 { out.append(Landed(icon: .person, place: "People", what: plural(n(.people), "person", "people"))) }
            if n(.lists) > 0 { out.append(Landed(icon: .text, place: "Lists", what: plural(n(.lists), "list", "lists"))) }
            if n(.collections) > 0 { out.append(Landed(icon: .book, place: "Collections", what: plural(n(.collections), "collection", "collections") + (s.things > 0 ? ", " + plural(s.things, "thing", "things") : ""))) }
            if n(.trackers) > 0 { out.append(Landed(icon: .data, place: "Trackers", what: plural(n(.trackers), "tracker", "trackers") + (s.trackerLogs > 0 ? ", " + plural(s.trackerLogs, "log", "logs") : ""))) }
            if n(.notes) > 0 { out.append(Landed(icon: .notebook, place: "Notes", what: plural(n(.notes), "note", "notes"))) }
            if n(.pages) > 0 { out.append(Landed(icon: .notebook, place: "Notebook", what: plural(n(.pages), "page", "pages") + (s.handwritten > 0 ? ", \(s.handwritten) handwritten" : ""))) }
            if n(.days) > 0 { out.append(Landed(icon: .sun, place: "Days", what: plural(n(.days), "day", "days"))) }
            if n(.calendars) > 0 { out.append(Landed(icon: .calendar, place: "Calendars", what: plural(n(.calendars), "calendar choice", "calendar choices"))) }
            if n(.learned) > 0 { out.append(Landed(icon: .spark, place: "What Mira learned", what: plural(n(.learned), "thing", "things"))) }
            return out
        }
        return job
    }
}
