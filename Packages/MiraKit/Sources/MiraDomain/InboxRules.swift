import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

// The Inbox's shared rules (feature review 04, Dec 19): what "waiting" means, the one duplicate
// test, where an undated line goes, and the default time an event gets. The badge, the header,
// the iPhone tab and Accept every guess all read these.

/// Where a captured line with no day goes, and the time an event gets when none was said.
public enum CaptureDefaults {
    /// Where the event form's time starts when an all-day event is given a time. Parse, the Inbox
    /// and the line card file an event with no time as all day (build 14, 5.34).
    public static let eventStartMinute = 12 * 60
    public static let eventDuration = 60

    /// The line says it has no day: "buy seeds someday", "anytime".
    public static func saysLoose(_ text: String) -> Bool {
        text.range(of: #"\b(anytime|someday|sometime)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// The day a captured task or event lands on: the day it names, else the day it was captured
    /// for (today, or the day page Add was opened on), unless it says "anytime" or "someday"
    /// (question 6), or "this week", which waits in Anytime under This week (5.8). Add, Siri and
    /// Ask all use this; a line on a notebook page with no day goes to Anytime instead.
    public static func day(for p: ParsedLine, capturedOn day: LocalDay) -> LocalDay? {
        p.day ?? (saysLoose(p.source) || RuleParser.saysThisWeek(p.source) ? nil : day)
    }
}

extension Queries {
    /// Lines older than this many days sit under "Older than two weeks" in the one Inbox list.
    /// Build 13, 3.1: they no longer move to a second tab ("Unsorted").
    public static let waitingDays = 14

    /// Every Inbox line, newest first: one list, whatever its age (build 13, 3.1).
    public func waitingInbox(today: LocalDay) -> [Entry] {
        inbox().reversed()
    }

    /// The same list split where its "Older than two weeks" heading goes, each part newest first.
    public func inboxByAge(today: LocalDay) -> (recent: [Entry], older: [Entry]) {
        let cutoff = today.adding(days: -Self.waitingDays)
        let all = waitingInbox(today: today)
        return (all.filter { LocalDay($0.createdAt) > cutoff }, all.filter { LocalDay($0.createdAt) <= cutoff })
    }

    /// Inbox lines older than two weeks, newest first: the part under the heading.
    public func olderInbox(today: LocalDay) -> [Entry] { inboxByAge(today: today).older }

    /// Everything waiting for her: every Inbox line, however old, plus erased lines still to
    /// settle. The badge, the Inbox header and the iPhone tab all show this one number.
    public func waitingCount(today: LocalDay) -> Int {
        inbox().count + erasedButOpen().count
    }

    /// The heading over the older part of the list.
    public static let olderHeading = "Older than two weeks"

    /// An open item this Inbox line starts with the same words as ("venue shortlist, 3 max" ≈
    /// "venue shortlist"), or nil. The card and Accept every guess both use this.
    public func duplicate(of entry: Entry, today: LocalDay) -> Entry? {
        let mine = entry.title.lowercased()
        let open: [Entry] = anytime() + items(on: today).map(\.entry)
        return open.first { e in
            e.id != entry.id && e.status == .open && e.title.count > 6 && mine.hasPrefix(e.title.lowercased())
        }
    }

    /// The lines "Accept every guess" files: waiting, with a readable guess, and not a possible
    /// duplicate (those need Merge or Keep both). Erased lines are never in it.
    public func acceptableGuesses(today: LocalDay) -> [Entry] {
        waitingInbox(today: today).filter { e in
            guard let g = e.suggestion, !g.isEmpty, g != "illegible" else { return false }
            return duplicate(of: e, today: today) == nil
        }
    }

    /// How much of today's sorting is done: filed ÷ (filed + waiting), for the Filed today ring.
    /// Everything filed today, newest first: lines Parse filed from today's pages and Inbox lines
    /// she filed herself, each with where it went. "Filed today" lists and counts this.
    /// True when the thing with this id was deleted (in Trash, or gone for good).
    func isInTrash(_ id: UUID) -> Bool {
        let any = try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.id == id })).first
        return any.map { $0.deletedAt != nil } ?? true
    }

    public func filedToday(today: LocalDay) -> [FiledLine] {
        let start = today.date()
        let sorted = MiraAction.Kind.sorted.rawValue
        let d = FetchDescriptor<MiraAction>(predicate: #Predicate { $0.kindRaw == sorted && $0.undoneAt == nil && $0.at >= start })
        let mine = ((try? context.fetch(d)) ?? []).map { a in
            FiledLine(at: a.at, text: a.what, filedTo: a.why, id: a.targetID,
                      inTrash: a.targetID.map(isInTrash) ?? false)
        }
        return (recentFilings(since: today) + mine).sorted { $0.at > $1.at }
    }

    /// Mira did, less what Filed today already lists beside it, so no line shows twice (build 14,
    /// 5.74): a filing from today's pages is in Filed today; Mira did keeps the rest.
    public func miraDidBesideFiledToday(today: LocalDay) -> [MiraAction] {
        // The same ids Filed today's rows open (2.3).
        let filed = Set(filedToday(today: today).compactMap(\.id))
        return miraDid().filter { a in !(a.targetID.map(filed.contains) ?? false) }
    }

    public func filedTodayFraction(today: LocalDay) -> Double {
        let filed = filedToday(today: today).count
        let waiting = waitingCount(today: today)
        return filed + waiting == 0 ? 0 : Double(filed) / Double(filed + waiting)
    }

    /// Everything the parser needs to know about her world (people, projects, habits), built in
    /// one place so every way in (notebook, Add, voice, photo, Siri, retype, import) reads the same.
    public func parseContext(day: LocalDay) -> ParseContext {
        let people = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        return ParseContext(pageDay: day, people: people.map(\.name), projects: projects().map(\.title),
                            habits: habits().map(\.title))
    }

    /// The Unsorted note: where older Inbox lines are folded.
    public func unsortedNote() -> Entry? {
        let notes = notes().filter { $0.topic == "Inbox" }
        return notes.first { $0.title == "Unsorted" } ?? notes.first
    }
}

extension Commands {
    /// Files an Inbox line the way she set it in the change drawer: what it is, its day (nil is
    /// Anytime; an event can't be Anytime, so it goes on today) and its project. An event with no
    /// time is all day, as everywhere else. A habit becomes a habit with the line's rhythm. One
    /// Undo puts it back in the Inbox as it was.
    public func fileAs(_ entry: Entry, kind: EntryKind, day: LocalDay?, project: Project?) throws -> Undo {
        var d = EntryDraft(entry)
        d.kind = kind
        d.day = kind == .note ? nil : day
        d.isAnytime = kind != .note && kind != .event && day == nil
        if d.day == nil { d.startMinute = nil; d.durationMinutes = nil }
        if kind == .event {
            if d.day == nil { d.day = today() }
            // No time said: all day, not an invented 12 PM (build 14, 5.34).
            if d.startMinute == nil { d.durationMinutes = nil }
        }
        d.project = project
        let edit = try save(entry, draft: d)
        let filed = file(entry)
        return Undo.combined(filed.message, [edit, filed])
    }

    /// The drawer's chips, kept for callers that still think in Today / Weekend / Anytime.
    public func fileAs(_ entry: Entry, kind: EntryKind, when: InboxWhen?, project: Project?, weekStart: Weekday) throws -> Undo {
        let day: LocalDay? = when.map { $0.day(today: today(), weekStart: weekStart) } ?? (entry.isAnytime ? nil : entry.day)
        return try fileAs(entry, kind: kind, day: day, project: project ?? entry.project)
    }

    /// Turns an Inbox line into a habit, with the rhythm its words give ("every sunday" is
    /// Sundays). The line goes; one Undo brings it back to the Inbox.
    public func fileAsHabit(_ entry: Entry) throws -> Undo {
        let rhythm = HabitRhythm(repeat: entry.repeatRule, start: entry.day ?? today())
        let (_, made) = try addHabit(title: entry.title, rhythm: rhythm)
        entry.deletedAt = Date()
        try? context.save()
        let mark = record(.sorted, what: entry.title, why: "habit", target: entry.id)
        return Undo("Made a habit, \(rhythm.label(unit: nil).lowercased())") { [self] in
            mark.undoneAt = Date()
            entry.deletedAt = nil
            try? made.revert()
            try? self.context.save()
        }
    }

    /// Saves the editor's changes to an Inbox line and files it there, as the prototype's editor
    /// does: "Saved · Fri". One Undo puts it back in the Inbox with Mira's guess.
    public func saveAndFile(_ entry: Entry, draft: EntryDraft) throws -> Undo {
        var d = draft
        d.state = .inbox
        let saved = try save(entry, draft: d)
        let filed = file(entry)
        return Undo.combined("Saved · \(place(of: entry))", [saved, filed])
    }

    /// "Keep in Inbox" from Add anything or the Watch: the line waits with Mira's guess and
    /// everything she read, so the card shows "not sure how to file" with a guess, not "couldn't
    /// file", and Accept files what the guess says (review 04, architect 12).
    @discardableResult
    public func keepInInbox(_ text: String, capturedOn day: LocalDay? = nil) throws -> (Entry, Undo) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let today = self.today()
        let parsed = RuleParser.parse(t, context: Queries(context).parseContext(day: day ?? today))
        let e = inboxEntry(parsed, capture: nil, today: today)
        try? context.save()
        return (e, Undo("In your Inbox") { [self] in
            self.context.delete(e)
            try? self.context.save()
        })
    }

    /// A photo of paper, read the way the notebook reads ink: a line the recogniser could hardly
    /// read waits in Inbox as "couldn't read this" to be typed out; the rest are filed as
    /// captured lines (review 04, architect 11). One Undo for all of it.
    public func fileCaptured(_ lines: [LineToFile], capturedOn: LocalDay? = nil, checked: Bool = false) -> (FileSummary, Undo) {
        var unreadable: [Entry] = []
        for line in lines where line.legibility < Legibility.threshold {
            let e = Entry(kind: .task, title: line.parsed.source, state: .inbox)
            e.suggestion = "illegible"
            e.sortOrder = Date().timeIntervalSinceReferenceDate
            context.insert(e)
            unreadable.append(e)
        }
        var (summary, undo) = fileCaptured(lines.filter { $0.legibility >= Legibility.threshold }.map(\.parsed), capturedOn: capturedOn,
                                           checked: checked)
        summary.inInbox += unreadable.count
        try? context.save()
        let made = unreadable
        return (summary, Undo(summary.label) { [self] in
            try undo.revert()
            for e in made { self.context.delete(e) }
            try? self.context.save()
        })
    }

    /// Takes a line out of the Inbox quietly: the ✕ on a card, "Deleted from Inbox".
    public func deleteFromInbox(_ entry: Entry) -> Undo {
        let undo = delete(entry)
        return Undo("Deleted from Inbox", revert: undo.revert)
    }

    /// Folds older Inbox lines into the Unsorted note, one line each, and takes them out of the
    /// Inbox: "Folded 2 into Unsorted". One Undo puts the lines back and the note as it was.
    public func foldIntoUnsorted(_ entries: [Entry]) -> Undo {
        let lines = entries.map { $0.sourceLine?.shownText ?? $0.title }.filter { !$0.isEmpty }
        guard !lines.isEmpty else { return Undo("Nothing to fold") {} }
        var made: Entry?
        let note: Entry
        if let n = Queries(context).unsortedNote() {
            note = n
        } else {
            let n = Entry(kind: .note, title: "Unsorted")
            n.topic = "Inbox"
            n.sortOrder = Date().timeIntervalSinceReferenceDate
            context.insert(n)
            made = n
            note = n
        }
        let bodyBefore = note.body
        note.body = ([note.body].filter { !$0.isEmpty } + lines).joined(separator: "\n")
        note.updatedAt = Date()
        let now = Date()
        for e in entries { e.deletedAt = now }
        try? context.save()
        return Undo("Folded \(entries.count) into Unsorted") { [self] in
            for e in entries { e.deletedAt = nil }
            if let made { self.context.delete(made) } else { note.body = bodyBefore }
            try? self.context.save()
        }
    }
}
