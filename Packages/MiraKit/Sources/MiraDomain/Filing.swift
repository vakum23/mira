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
    /// For a typed line, which of the page's typed lines it is (0 is the first). Two typed lines
    /// with the same words are two lines, so each is filed once.
    public var typedIndex: Int?
    /// What she settled in the review rows; nil for a line filed without one.
    public var review: Review?

    /// She has checked this line, so it's filed as it stands: a learned rule or a heading on the
    /// page never changes what she picked, and a line she left for Inbox waits there.
    public struct Review: Sendable, Equatable {
        /// She said what it is.
        public var pickedKind: Bool
        /// She picked its project, or "No project".
        public var pickedProject: Bool
        public init(pickedKind: Bool = false, pickedProject: Bool = false) {
            self.pickedKind = pickedKind
            self.pickedProject = pickedProject
        }
    }

    public init(parsed: ParsedLine, bounds: LineBounds? = nil, legibility: Double = 1, typedIndex: Int? = nil) {
        self.parsed = parsed
        self.bounds = bounds
        self.legibility = legibility
        self.typedIndex = typedIndex
    }
}

/// What one Parse did, for the "Filed 6 · 1 in Inbox" chip.
public struct FileSummary: Equatable, Sendable {
    public var filed: Int
    public var inInbox: Int
    public var skipped: Int
    /// The ids of the things this parse made (tasks, events, notes, habits, collection things),
    /// so a caller can say exactly what came from it (the welcome's sample) without diffing the store.
    public var made: [UUID] = []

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
        var reverts: [() -> Void] = []
        var summary = FileSummary(filed: 0, inInbox: 0, skipped: 0)
        let before = page.parsedAt
        // Erased lines don't count: the same words written again are read again.
        var filedAlready = FiledLines(page)
        var order = (page.lines ?? []).map(\.order).max() ?? -1
        let queries = Queries(context)
        let projects = queries.projects()
        let people = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        let today = page.day ?? self.today()
        let collections = queries.collections()
        // Each list is fetched once for the whole page, not once per line (architect 14).
        let trackers = queries.trackers()
        let habits = queries.habits()
        // The whole page is read at once: a line that is just a project's or a collection's name
        // is a heading, and the lines under it go there until the next heading.
        var heading: (name: String, project: Project?, collection: LibraryCollection?)?

        for item in lines {
            var p = item.parsed
            guard !filedAlready.claim(item, on: page) else {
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

            // Left for Inbox in the review: it waits there, whatever a rule or a heading says.
            if item.review != nil, p.confidence < gate {
                created.append(inboxEntry(p, capture: capture, today: today))
                capture.mark = "in Inbox"
                summary.inInbox += 1
                continue
            }
            let picked = item.review?.pickedKind == true

            let bare = p.source.trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: ":")).lowercased()
            if !picked, p.day == nil, p.startMinute == nil, !bare.isEmpty {
                if let project = projects.first(where: { $0.title.lowercased() == bare }) {
                    heading = (project.title, project, nil)
                    capture.mark = "heading · \(project.title)"
                    continue
                }
                if let col = collections.first(where: { $0.title.lowercased() == bare }) {
                    heading = (col.title, nil, col)
                    capture.mark = "heading · \(col.title)"
                    continue
                }
            }

            // Under a collection's heading, plain lines are things for it ("Books:" then "Piranesi").
            if !picked, let col = heading?.collection, p.kind == .task || p.kind == .note, p.day == nil, p.startMinute == nil,
               p.repeatRule == nil {
                let title = (p.title.isEmpty ? p.source : p.title).trimmingCharacters(in: .whitespacesAndNewlines)
                let thing = CollectionItem(title: title, creator: nil, status: "", collection: col)
                thing.sortOrder = Commands.lastItemOrder(in: col, besides: thing)
                context.insert(thing)
                created.append(thing)
                capture.mark = "\(col.title.lowercased()) · added"
                created.append(record(.added, what: "Added “\(title)” to \(col.title)",
                                      why: "It was under “\(col.title)” on the page", target: thing.id))
                summary.filed += 1
                continue
            }

            // Checked lines already show what the rule says, so it's only counted when it still holds.
            let rule = item.review == nil ? applyRule(to: &p, projects: projects) : creditRule(for: p, projects: projects)
            if let rule { reverts.append { rule.uses -= 1 } }
            let underHeading = heading?.project != nil && p.project == nil && item.review?.pickedProject != true
            if underHeading { p.project = heading?.name }

            switch p.kind {
            case .mood:
                // Only counted as filed when something was written; with no mood tracker it waits
                // in Inbox (review 04, architect 6).
                if let tracker = trackers.first(where: { $0.kind == .mood }) {
                    let log = TrackerLog(day: p.day ?? today, value: MoodScale.value(for: p.mood ?? ""), label: p.mood, tracker: tracker)
                    context.insert(log)
                    created.append(log)
                    created.append(record(.logged, what: "Logged your mood as \(p.mood ?? "")",
                                          why: "You wrote how you feel", target: log.id))
                    capture.mark = "mood · \(p.mood ?? "")"
                    summary.filed += 1
                } else {
                    created.append(inboxEntry(p, capture: capture, today: today))
                    capture.mark = "in Inbox"
                    summary.inInbox += 1
                }

            case .habit:
                if let habit = habits.first(where: { $0.title == p.habit }) {
                    let day = p.day ?? today
                    // Already logged that day (a widget tap, the same words on another page): no
                    // second log, as Commands.log and LogHabitIntent guard.
                    let logged = (habit.logs ?? []).contains { $0.dayISO == day.iso && $0.deletedAt == nil }
                    if !logged || habit.rhythm.isAmount {
                        let log = HabitLog(day: day, value: 1, habit: habit)
                        context.insert(log)
                        created.append(log)
                        created.append(record(.logged, what: "Checked off \(habit.title)",
                                              why: "It names your habit", target: log.id))
                    }
                    let streak = queries.stats(for: habit, today: day).streak
                    capture.mark = "habit · day \(streak)"
                    summary.filed += 1
                } else {
                    created.append(inboxEntry(p, capture: capture, today: today))
                    capture.mark = "in Inbox"
                    summary.inInbox += 1
                }

            case _ where !picked && p.source.lowercased().hasPrefix("finished ") && finishedItem(p.source) != nil:
                // "finished ember year!!": mark it finished in its collection.
                let item = finishedItem(p.source)!
                let before = (item.tags, item.finishedAt)
                if let next = ThingRules.tagsOnFinish(item.tags, start: item.collection?.startTag, finish: item.collection?.finishTag) {
                    item.tags = next
                }
                item.finishedAt = Date()
                let name = item.collection?.title.lowercased() ?? "library"
                capture.mark = "\(name) · finished\nmarked finished in \(item.collection?.title ?? "Library")"
                reverts.append { item.tags = before.0; item.finishedAt = before.1 }
                let done = record(.tagged, what: "Marked \(item.title) finished", why: "You wrote “finished”", target: item.id)
                done.tagsBefore = before.0
                done.startedBefore = item.startedAt
                done.finishedBefore = before.1
                created.append(done)
                summary.filed += 1

            case _ where !picked && Self.startWords.contains(where: { p.source.lowercased().hasPrefix($0) }) && finishedItem(p.source) != nil:
                // "started piranesi": tag it started in its collection.
                let item = finishedItem(p.source)!
                let before = (item.tags, item.startedAt)
                if let next = ThingRules.tagsOnStart(item.tags, start: item.collection?.startTag, finish: item.collection?.finishTag) {
                    item.tags = next
                }
                item.startedAt = item.startedAt ?? Date()
                let name = item.collection?.title.lowercased() ?? "library"
                capture.mark = "\(name) · started"
                reverts.append { item.tags = before.0; item.startedAt = before.1 }
                let started = record(.tagged, what: "Marked \(item.title) started", why: "You wrote that you started it", target: item.id)
                started.tagsBefore = before.0
                started.startedBefore = before.1
                started.finishedBefore = item.finishedAt
                created.append(started)
                summary.filed += 1

            case .task where !picked && p.repeatRule != nil && p.startMinute == nil && p.confidence >= gate:
                // "call mom every sunday": a new habit with the rhythm the words give, made the
                // way Add makes one (review 04, architect 2).
                let title = p.title.isEmpty ? p.source : p.title
                let rhythm = HabitRhythm(repeat: p.repeatRule, start: p.day ?? today)
                if let (habit, made) = try? addHabit(title: title, rhythm: rhythm) {
                    reverts.append { try? made.revert() }
                    created.append(record(.habit, what: "Made a habit: \(habit.title)", why: "You wrote how often", target: habit.id))
                    capture.mark = "habit · \(rhythm.label(unit: nil))\nnew habit"
                    summary.filed += 1
                }

            case .task, .event, .note:
                let confident = p.confidence >= gate
                let kind: EntryKind = p.kind == .event ? .event : p.kind == .note ? .note : .task
                // An event always has a day: with none said, the page's (build 14, 5.33). With no
                // time said, it's all day (5.34).
                if kind == .event, p.day == nil || p.isAnytime { p.day = today; p.isAnytime = false }
                let e = Entry(kind: kind, title: p.title.isEmpty ? p.source : p.title, day: p.day,
                              startMinute: p.startMinute, durationMinutes: p.durationMinutes ?? (p.startMinute == nil ? nil : 60),
                              isAnytime: p.isAnytime && kind != .note, state: confident ? .filed : .inbox)
                e.body = p.detail ?? ""
                e.repeatRule = p.repeatRule
                e.topic = p.topic
                if p.isDone { e.status = .done; e.doneAt = Date() }
                e.project = projects.first { $0.title == p.project }
                e.people = people.named(p.people)
                e.sourceLine = capture
                e.sortOrder = Date().timeIntervalSinceReferenceDate + Double(order)
                if !confident { e.suggestion = p.suggestionLabel(today: today) }
                context.insert(e)
                created.append(e)
                capture.mark = confident ? mark(for: p, today: today) : "in Inbox"
                if confident {
                    summary.filed += 1
                    let what = kind == .note ? "a note" : kind == .event ? "an event" : "a task"
                    let place = e.project.map { " in \($0.title)" } ?? (e.topic.map { " under \($0)" } ?? "")
                    created.append(record(.filed, what: "Filed “\(e.title)” as \(what)\(place)",
                                          why: Self.why(for: p, rule: rule, heading: underHeading ? heading?.name : nil, today: today),
                                          target: e.id))
                } else { summary.inInbox += 1 }
            }
        }

        summary.made = created.compactMap { m in
            switch m {
            case let e as Entry: e.id
            case let h as Habit: h.id
            case let i as CollectionItem: i.id
            default: nil
            }
        }
        page.parsedAt = Date()
        try? context.save()

        let undo = Undo(summary.label) { [self] in
            for model in created.reversed() { self.context.delete(model) }
            for r in reverts.reversed() { r() }
            page.parsedAt = before
            try? self.context.save()
        }
        return (summary, undo)
    }

    /// "Tomorrow", "Sat" within the week, "Jan 9" further out.
    static func shortDay(_ d: LocalDay, today: LocalDay) -> String {
        let gap = today.days(until: d)
        if gap == 1 { return "tomorrow" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = gap > 1 && gap < 7 ? "EEE" : "MMM d"
        return f.string(from: d.date())
    }

    static let startWords = ["started ", "starting ", "began ", "start reading ", "started reading ", "started watching "]

    /// A collection item a "finished …" line names, such as "Ember Year" in "finished ember year!!".
    func finishedItem(_ source: String) -> CollectionItem? {
        let line = source.lowercased()
        let items = (try? context.fetch(FetchDescriptor<CollectionItem>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        // Whole words only, and the longest title wins: "finished writing" doesn't finish a
        // book called "It", and "finished the it crowd" picks "The IT Crowd" (audit, Dec 18).
        let words = Self.words(line)
        return items
            .filter { !$0.title.isEmpty && Self.contains(words, Self.words($0.title.lowercased())) }
            .max { $0.title.count < $1.title.count }
    }

    static func words(_ s: String) -> [Substring] {
        s.split { !$0.isLetter && !$0.isNumber && $0 != "'" && $0 != "’" }
    }

    static func contains(_ line: [Substring], _ title: [Substring]) -> Bool {
        guard !title.isEmpty, title.count <= line.count else { return false }
        return (0...(line.count - title.count)).contains { i in Array(line[i..<(i + title.count)]) == title }
    }

    /// Mira's pencil mark beside a filed line: "8:00 PM", "anytime", "note · Ideas".
    func mark(for p: ParsedLine, today: LocalDay) -> String {
        switch p.kind {
        case .note: return p.topic.map { "note · \($0)" } ?? (p.project.map { "note · \($0)" } ?? "note")
        case .mood: return "mood · \(p.mood ?? "")"
        case .habit: return "habit"
        case .task, .event:
            var parts: [String] = [p.kind == .event ? "event" : "task"]
            if let d = p.day, d != today { parts.append(Self.shortDay(d, today: today)) }
            if p.day == today && p.startMinute == nil { parts.append("today") }
            if let m = p.startMinute {
                let t = Labels.time(minute: m)
                // "Sat 2 PM", not "Sat · 2 PM".
                if let last = parts.last, parts.count > 1, p.day != today { parts[parts.count - 1] = last + " " + t } else { parts.append(t) }
            }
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

    /// The newest notebook page for `day`, if one exists. A day can hold several pages.
    public func page(on day: LocalDay) -> Page? {
        let iso = day.iso
        return (try? context.fetch(FetchDescriptor<Page>(
            predicate: #Predicate { $0.deletedAt == nil && $0.dayISO == iso },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)])))?.first
    }

    /// Every page, newest first by the page's own date (`Page.dateOrder`), whatever was edited last.
    public func pages() -> [Page] {
        Page.dateOrder((try? context.fetch(FetchDescriptor<Page>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [])
    }

    /// Library › Notebook's months: newest month first, each month's pages newest first by date.
    /// Pages with no readable date come last, in a group of their own (month nil).
    public func pagesByMonth(matching text: String = "") -> [(month: LocalDay?, pages: [Page])] {
        var out: [(month: LocalDay?, pages: [Page])] = []
        for p in pages(matching: text) {
            let month = p.day.flatMap { LocalDay(year: $0.year, month: $0.month, day: 1) }
            if let i = out.lastIndex(where: { $0.month == month }) { out[i].pages.append(p) } else { out.append((month, [p])) }
        }
        return out
    }

    /// Pages whose words (written or typed) contain the text, newest first.
    public func pages(matching text: String) -> [Page] {
        let q = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return pages() }
        return pages().filter { p in
            (p.typedText ?? "").lowercased().contains(q) || p.shownLines.contains { $0.text.lowercased().contains(q) }
        }
    }

    /// What Mira filed from your pages lately, newest first: when, the line, and where it went.
    /// Only what was filed: a line left in Inbox isn't, nor a heading, nor one whose thing still
    /// waits there. When she files it from the Inbox it counts once, as hers (build 14, 5.37).
    ///
    /// Each carries the thing's id, so its row opens it (build 14, 2.3), and whether it has since
    /// gone to Trash.
    public func recentFilings(since day: LocalDay) -> [FiledLine] {
        pages().filter { p in p.parsedAt != nil && (LocalDay(iso: p.dayISO) ?? day) >= day }
            .flatMap { p in p.shownLines.filter(\.countsAsFiled).sorted { $0.order < $1.order }
                .map { FiledLine(at: p.parsedAt!, text: $0.entry?.title ?? $0.text, filedTo: $0.filedTo,
                                 id: $0.entry?.id, inTrash: $0.entry?.deletedAt != nil) } }
            .sorted { $0.at > $1.at }
    }

    /// The newest filed tasks, events and notes, newest first, for Search's Latest card.
    public func latest(_ limit: Int = 5) -> [Entry] {
        let letGo = EntryStatus.letGo.rawValue
        var d = FetchDescriptor<Entry>(predicate: #Predicate { $0.deletedAt == nil && $0.stateRaw == "filed" && $0.statusRaw != letGo },
                                       sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        d.fetchLimit = limit
        return (try? context.fetch(d)) ?? []
    }

    /// The handwritten lines on your pages that match the words, by the same rule as Search
    /// (word starts, every word): "art" doesn't find "start".
    public func pageLines(matching text: String, limit: Int = 4, today: LocalDay = .today()) -> [(page: Page, text: String)] {
        Array(search(text, kinds: [.handwriting], today: today).compactMap { hit -> (page: Page, text: String)? in
            guard case .page(let p, _)? = target(of: hit.doc) else { return nil }
            return (p, hit.doc.title)
        }.prefix(limit))
    }

    /// How many pages have writing Mira hasn't read yet.
    public func unparsedPageCount() -> Int { pages().filter(\.hasUnparsedChanges).count }

    /// A page by its id, for links from the Library and search.
    public func page(id: UUID) -> Page? {
        (try? context.fetch(FetchDescriptor<Page>(predicate: #Predicate { $0.id == id })))?.first
    }

    /// The day's record. CloudKit can't keep it to one per day: two devices that each start,
    /// close or tick a routine step before they sync each make one. So every live record for the
    /// day folds into one, the same one on every device (the lowest id): the earliest start, the
    /// latest close, every step ticked on either, dismissed if either was. The others are marked
    /// deleted, and the next save syncs that.
    public func dayRecord(on day: LocalDay) -> DayRecord? {
        let iso = day.iso
        let all = ((try? context.fetch(FetchDescriptor<DayRecord>(predicate: #Predicate { $0.dayISO == iso && $0.deletedAt == nil }))) ?? [])
            .sorted { $0.id.uuidString < $1.id.uuidString }
        guard let keep = all.first else { return nil }
        for other in all.dropFirst() { Self.fold(other, into: keep) }
        return keep
    }

    static func fold(_ other: DayRecord, into keep: DayRecord) {
        if let s = other.startedAt, keep.startedAt.map({ s < $0 }) ?? true {
            keep.startedAt = s
            if !other.intention.isEmpty { keep.intention = other.intention }
        }
        if keep.intention.isEmpty { keep.intention = other.intention }
        if let c = other.closedAt, keep.closedAt.map({ c > $0 }) ?? true {
            keep.closedAt = c
            if !other.closeNote.isEmpty { keep.closeNote = other.closeNote }
        }
        if keep.closeNote.isEmpty { keep.closeNote = other.closeNote }
        keep.dismissedStart = keep.dismissedStart || other.dismissedStart
        keep.doneStepIDs = Array(Set(keep.doneStepIDs).union(other.doneStepIDs)).sorted()
        other.deletedAt = Date()
    }

    public func routines() -> [Routine] {
        (try? context.fetch(FetchDescriptor<Routine>(
            predicate: #Predicate { $0.deletedAt == nil },
            // Her order first (they can be dragged), then by time as before.
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.timeMinute)]))) ?? []
    }
}

extension Page {
    /// Newest first by the page's date (the day it is for, not when it was made or edited); two
    /// pages of one day newest made first; then by id, so the order never shuffles. A page with
    /// no readable date goes last.
    public static func dateOrder(_ pages: [Page]) -> [Page] {
        pages.map { ($0, $0.day) }.sorted { a, b in
            switch (a.1, b.1) {
            case let (x?, y?) where x != y: return x > y
            case (_?, nil): return true
            case (nil, _?): return false
            default:
                if a.0.createdAt != b.0.createdAt { return a.0.createdAt > b.0.createdAt }
                return a.0.id.uuidString < b.0.id.uuidString
            }
        }.map(\.0)
    }

    public var day: LocalDay? { LocalDay(iso: dayISO) }
}

extension Commands {
    /// The notebook page for `day`, made on first use on `paper` (her default paper, so the page
    /// doesn't change under her pen from the lined paper she saw to dots).
    public func page(for day: LocalDay, paper: String = "lined") -> Page {
        if let p = Queries(context).page(on: day) { return p }
        let p = Page(day: day)
        p.paper = Page.paperID(paper)
        context.insert(p)
        try? context.save()
        return p
    }

    /// Saves ink as the user writes. Ink has its own undo in the canvas, so no toast.
    ///
    /// With `strokes` (each stroke's bounds), lines Mira read whose ink is gone are marked
    /// erased, so their words stop showing anywhere ("From your page", search, thumbnails);
    /// ink that comes back with Undo brings them back. Filed items stay. `previous` is the
    /// strokes before this change: with it, a line comes back only when those same strokes do,
    /// not when something new is written where it was.
    public func setDrawing(_ data: Data, on page: Page, strokes: [LineBounds]? = nil, previous: [LineBounds]? = nil) {
        guard page.drawing != data else { return }
        page.drawing = data
        page.updatedAt = Date()
        if let strokes { markErased(on: page, strokes: strokes, previous: previous) }
        try? context.save()
    }

    /// Puts new ink on a page with an Undo that brings back what was there, nothing included
    /// (the welcome's first page, read again after Back).
    public func replaceDrawing(_ data: Data, on page: Page) -> Undo {
        let old = page.drawing
        setDrawing(data, on: page)
        return Undo("Ink") { [self] in
            page.drawing = old
            page.updatedAt = Date()
            try? self.context.save()
        }
    }

    /// Checks every page's lines against its ink once, so lines erased before Mira marked
    /// erasing (or on another device) stop showing too. Pages with no ink saved are skipped.
    /// Returns how many lines changed.
    @discardableResult
    public func markErasedOnAllPages(strokes: (Data) -> [LineBounds]) -> Int {
        var changed = 0
        for page in Queries(context).pages() {
            guard let data = page.drawing, !data.isEmpty else { continue }
            let before = (page.lines ?? []).map { $0.bounds?.erasedAt == nil }
            markErased(on: page, strokes: strokes(data))
            changed += zip(before, (page.lines ?? []).map { $0.bounds?.erasedAt == nil }).filter { $0 != $1 }.count
        }
        if changed > 0 { try? context.save() }
        return changed
    }

    /// Marks each handwritten line erased or written again, from the strokes on its page.
    ///
    /// An erased line stays erased when new writing goes where it was: it comes back only when
    /// the strokes that covered it come back (canvas Undo), matched by `InkCoverage.fingerprint`.
    /// Lines erased before Mira kept that (or with no `previous` strokes) come back on any ink.
    public func markErased(on page: Page, strokes: [LineBounds], previous: [LineBounds]? = nil, at now: Date = Date()) {
        for line in page.lines ?? [] {
            guard var b = line.bounds else { continue }
            let written = InkCoverage.stillWritten(b, strokes: strokes)
            if written && b.erasedAt != nil {
                if let was = b.erasedInk, was != InkCoverage.fingerprint(b, strokes: strokes) { continue }
                b.erasedAt = nil
                b.erasedInk = nil
                line.bounds = b
            } else if !written && b.erasedAt == nil {
                b.erasedAt = now
                b.erasedInk = previous.flatMap { InkCoverage.fingerprint(b, strokes: $0) }
                line.bounds = b
            }
        }
    }

    /// Starts a new page on `day`, after any already there.
    @discardableResult
    public func newPage(on day: LocalDay, paper: String = "lined") -> (Page, Undo) {
        let p = makePage(on: day, paper: paper)
        try? context.save()
        return (p, Undo("New page") { [self] in
            self.context.delete(p)
            try? self.context.save()
        })
    }

    /// The inserting half of `newPage`: a page on `day`, not saved yet.
    func makePage(on day: LocalDay, paper: String = "lined") -> Page {
        let p = Page(day: day)
        p.paper = paper
        context.insert(p)
        return p
    }

    /// Parse found nothing new (say, only ink was erased): the page counts as read, so its
    /// "not parsed" mark and Parse's dot go away instead of waiting forever (sweep 3).
    public func markRead(_ page: Page) -> Undo {
        let before = page.parsedAt
        page.parsedAt = Date()
        try? context.save()
        return Undo("Nothing new to read") { [self] in
            page.parsedAt = before
            try? self.context.save()
        }
    }

    /// Takes back what Parse made of one line: the item goes, and the line waits to be parsed
    /// again. The line's record is deleted, not left behind with no page; Undo makes it again
    /// and links the item back to it.
    public func unfile(_ line: CaptureLine) -> Undo {
        let entry = line.entry
        let page = line.page
        let kept = (text: line.text, order: line.order, confidence: line.confidence, mark: line.mark, bounds: line.boundsData)
        let parsedAt = page?.parsedAt
        let updatedAt = page?.updatedAt
        let now = Date()
        entry?.deletedAt = now
        entry?.sourceLine = nil
        context.delete(line)
        page?.updatedAt = now
        try? context.save()
        return Undo("Undone. Your ink stays.") { [self] in
            let back = CaptureLine(text: kept.text, order: kept.order, confidence: kept.confidence, page: page)
            back.mark = kept.mark
            back.boundsData = kept.bounds
            self.context.insert(back)
            entry?.deletedAt = nil
            entry?.sourceLine = back
            page?.parsedAt = parsedAt
            if let updatedAt { page?.updatedAt = updatedAt }
            try? self.context.save()
        }
    }

    /// Sends a filed line's item back to the Inbox, to sort later (the line's pop-over).
    public func sendToInbox(_ line: CaptureLine) throws -> Undo {
        guard let entry = line.entry else { throw DomainError.emptyTitle }
        let mark = line.mark
        let state = entry.state
        entry.state = .inbox
        line.mark = "in Inbox"
        try? context.save()
        return Undo("Sent to Inbox") { [self] in
            entry.state = state
            line.mark = mark
            try? self.context.save()
        }
    }

    /// Changes what a parsed line became: a task, an event or a note.
    public func refile(_ line: CaptureLine, as kind: EntryKind) throws -> Undo {
        guard let entry = line.entry else { throw DomainError.emptyTitle }
        let mark = line.mark
        var d = EntryDraft(entry)
        d.kind = kind
        // Picked from the Inbox mark: filing it as something files it.
        if d.state == .inbox { d.state = .filed }
        // An event has a day (the page's when it had none) and, with no time said, is all day
        // (build 14, 5.34: it was put at an invented 12 PM).
        if kind == .event && (d.day == nil || d.isAnytime) {
            d.day = line.page?.day ?? today()
            d.isAnytime = false
        }
        if kind == .event && d.startMinute == nil { d.durationMinutes = nil }
        if kind == .note { d.isAnytime = false }
        let undo = try save(entry, draft: d)
        let label = kind == .event ? "event" : kind == .note ? "note" : "task"
        var parts = mark.components(separatedBy: "\n")
        let rest = mark.hasPrefix("in Inbox") ? [] : (parts.first ?? "").components(separatedBy: " · ").dropFirst()
        parts[0] = ([label] + rest).joined(separator: " · ")
        line.mark = parts.joined(separator: "\n")
        try? context.save()
        return Undo(kind == .event ? "Changed to an event" : "Changed to a \(label)") { [self] in
            try undo.revert()
            line.mark = mark
            try? self.context.save()
        }
    }

    /// Adds a typed line to the page, for iPhone, Mac and anyone without a Pencil.
    ///
    /// With `headingIfFirst`, the first line typed on an empty page (no heading, lines or ink)
    /// becomes its heading, as in the prototype. Undo takes away this line only, whatever was
    /// added after it.
    public func appendLine(_ text: String, to page: Page, headingIfFirst: Bool = false) -> Undo {
        typeLine(text, on: page, headingIfFirst: headingIfFirst)
    }

    /// Moves a page to Trash. Its items stay unless `deleteItems` is true.
    ///
    /// With `blankPaper`, a blank page on that paper takes its place today, so deleting the only
    /// page never leaves the notebook with nothing to write on (build 14, 5.46). Undo takes the
    /// blank page away again and brings the page back.
    public func delete(_ page: Page, deleteItems: Bool, blankPaper: String? = nil) -> Undo {
        let now = Date()
        page.deletedAt = now
        let items = deleteItems ? (page.lines ?? []).compactMap(\.entry).filter { $0.deletedAt == nil } : []
        for e in items { e.deletedAt = now }
        let blank = blankPaper.map { makePage(on: today(), paper: Page.paperID($0)) }
        try? context.save()
        let said = items.isEmpty ? "Page in Trash · items kept" : "Page and its items in Trash"
        return Undo(blank == nil ? said : said + " · new blank page") { [self] in
            if let blank { self.context.delete(blank) }
            page.deletedAt = nil
            for e in items { e.deletedAt = nil }
            try? self.context.save()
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

    /// One line of text on the page: typed, or written by hand and kept as text (pages brought
    /// in from elsewhere and the sample pages). Stored in `typedText` one per line; a line that
    /// starts with "✎ " is shown in her handwriting, and one that starts with "# " is the heading.
    public struct TextLine: Hashable, Sendable {
        public var text: String
        public var inHand: Bool
    }

    private var rawLines: [String] {
        (typedText ?? "").split(separator: "\n").map(String.init).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    /// The heading written at the top of the page, such as "club + odds and ends".
    public var heading: String? {
        rawLines.first { $0.hasPrefix("# ") }.map { String($0.dropFirst(2)) }
    }

    /// The page's text lines under the heading, in order.
    public var textLines: [TextLine] {
        rawLines.filter { !$0.hasPrefix("# ") }.map {
            $0.hasPrefix("✎ ") ? TextLine(text: String($0.dropFirst(2)), inHand: true) : TextLine(text: $0, inHand: false)
        }
    }

    /// The words of every text line, for Parse.
    public var typedLines: [String] { textLines.map(\.text) }

    /// The page's capture line for a text line, once Parse has read it.
    public func capture(for text: String) -> CaptureLine? {
        (lines ?? []).first { $0.text == text && $0.bounds == nil }
    }

    /// The capture for the text line at `index`: two lines with the same words each have their
    /// own (the second "call mom" matches the second capture of it, not the first).
    public func capture(forTextLine index: Int) -> CaptureLine? {
        let all = textLines
        guard all.indices.contains(index) else { return nil }
        let key = FiledLines.key(all[index].text)
        let nth = all[..<index].filter { FiledLines.key($0.text) == key }.count
        let captures = shownLines.filter { $0.bounds == nil && FiledLines.key($0.text) == key }
        return captures.indices.contains(nth) ? captures[nth] : nil
    }
}

extension Page {
    /// The lines Mira read that are still on the page, top to bottom: erased writing is left out
    /// everywhere. Sorted here because a relationship has no order of its own.
    public var shownLines: [CaptureLine] { (lines ?? []).filter { !$0.isErased }.sorted { $0.order < $1.order } }
}

/// One line in Filed today: when, the words, where it went, the thing's id (nil when nothing was
/// made, such as a habit tick), and whether that thing is in Trash now.
public struct FiledLine: Sendable {
    public let at: Date
    public let text: String
    public let filedTo: String
    public let id: UUID?
    public let inTrash: Bool
}

extension CaptureLine {
    /// Its ink was erased from the page.
    public var isErased: Bool { bounds?.erasedAt != nil }

    /// The words as written, for "from your page" quotes; nil once they're erased.
    public var shownText: String? { isErased ? nil : text }

    /// Where the line went, Mira's mark beside it: "task · today", "8:00 PM", "in Inbox".
    public var filedTo: String { mark.components(separatedBy: "\n").first ?? "" }

    /// Mira's note in the margin, when she has one: "petco is on your walk route". None once
    /// the writing it was about is erased.
    public var marginNote: String? {
        guard !isErased else { return nil }
        let parts = mark.components(separatedBy: "\n")
        return parts.count > 1 && !parts[1].isEmpty ? parts[1] : nil
    }

    /// Waiting in Inbox to be sorted.
    public var isInInbox: Bool { filedTo == "in Inbox" }

    /// Parse filed it as a thing: not left in Inbox (even if she has filed it since, which counts
    /// as hers), not a heading, and not a thing still waiting there.
    public var countsAsFiled: Bool {
        !filedTo.isEmpty && !isInInbox && !filedTo.hasPrefix("heading · ") && entry?.state != .inbox
    }
}

// MARK: - Spoken and photographed capture

extension Commands {
    /// A line Mira isn't sure of, waiting in Inbox with everything she read kept (title, day, time,
    /// project, people), so Accept files exactly what the guess chip says, wherever it came from.
    func inboxEntry(_ p: ParsedLine, capture: CaptureLine?, today: LocalDay) -> Entry {
        let kind: EntryKind = p.kind == .event ? .event : p.kind == .note ? .note : .task
        let e = Entry(kind: kind, title: (p.title.isEmpty ? p.source : p.title).trimmingCharacters(in: .whitespacesAndNewlines),
                      day: kind == .note ? nil : p.day, startMinute: p.startMinute,
                      durationMinutes: p.durationMinutes ?? (p.startMinute == nil ? nil : 60),
                      isAnytime: kind != .note && p.day == nil && p.isAnytime, state: .inbox)
        e.body = p.detail ?? ""
        e.repeatRule = p.repeatRule
        e.topic = p.topic
        e.project = Queries(context).projects().first { $0.title == p.project }
        let people = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        e.people = people.filter { p.people.contains($0.name) }
        e.suggestion = p.suggestionLabel(today: today)
        e.sourceLine = capture
        e.sortOrder = Date().timeIntervalSinceReferenceDate
        context.insert(e)
        return e
    }

    /// Files what was said aloud or read off a photo of paper, with one Undo for all of it.
    ///
    /// Each line is read the way the notebook reads it: a habit named is checked off, a mood is
    /// logged, "every sunday" with no time makes a habit, and tasks, events and notes are filed.
    /// No day said means the day it was captured for (today, or the day Add was opened on),
    /// unless it says "anytime" or "someday", as in Add anything. Anything Mira isn't sure of
    /// waits in Inbox with her guess and everything she read, so Accept files what the guess says.
    ///
    /// `checked`: she has been through the rows, so each line is filed as it stands: Anytime stays
    /// Anytime, and a learned rule doesn't change what she set.
    public func fileCaptured(_ parsed: [ParsedLine], capturedOn: LocalDay? = nil, gate: Double = 0.7,
                             checked: Bool = false) -> (FileSummary, Undo) {
        var created: [any PersistentModel] = []
        var reverts: [() -> Void] = []
        var summary = FileSummary(filed: 0, inInbox: 0, skipped: 0)
        let today = self.today()
        let onDay = capturedOn ?? today
        let queries = Queries(context)
        let projects = queries.projects()
        let habits = queries.habits()
        let trackers = queries.trackers()
        let people = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        for var p in parsed {
            let rule = !checked ? applyRule(to: &p, projects: projects)
                : p.confidence >= gate ? creditRule(for: p, projects: projects) : nil
            if let rule { reverts.append { rule.uses -= 1 } }
            let title = (p.title.isEmpty ? p.source : p.title).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { summary.skipped += 1; continue }
            if !checked, p.kind == .task || p.kind == .event { p.day = CaptureDefaults.day(for: p, capturedOn: onDay) }

            if p.kind == .habit, let habit = habits.first(where: { $0.title == p.habit }) {
                let day = p.day ?? onDay
                let logged = (habit.logs ?? []).contains { $0.dayISO == day.iso && $0.deletedAt == nil }
                if !logged || habit.rhythm.isAmount {
                    let log = HabitLog(day: day, value: 1, habit: habit)
                    context.insert(log)
                    created.append(log)
                    created.append(record(.logged, what: "Checked off \(habit.title)", why: "It names your habit", target: log.id))
                }
                summary.filed += 1
                continue
            }
            if p.kind == .mood, let tracker = trackers.first(where: { $0.kind == .mood }) {
                let log = TrackerLog(day: p.day ?? onDay, value: MoodScale.value(for: p.mood ?? ""), label: p.mood, tracker: tracker)
                context.insert(log)
                created.append(log)
                created.append(record(.logged, what: "Logged your mood as \(p.mood ?? "")", why: "You wrote how you feel", target: log.id))
                summary.filed += 1
                continue
            }

            let fileable = p.kind == .task || p.kind == .event || p.kind == .note
            let confident = fileable && p.confidence >= gate
            guard confident else {
                created.append(inboxEntry(p, capture: nil, today: today))
                summary.inInbox += 1
                continue
            }
            if p.kind == .task, p.repeatRule != nil, p.startMinute == nil {
                let rhythm = HabitRhythm(repeat: p.repeatRule, start: p.day ?? onDay)
                if let (habit, made) = try? addHabit(title: title, rhythm: rhythm) {
                    reverts.append { try? made.revert() }
                    created.append(record(.habit, what: "Made a habit: \(habit.title)", why: "You said how often", target: habit.id))
                    summary.filed += 1
                }
                continue
            }
            let kind: EntryKind = p.kind == .event ? .event : p.kind == .note ? .note : .task
            let day: LocalDay? = kind == .note ? nil : p.day ?? (kind == .event ? onDay : nil)
            // No time said: an event is all day (build 14, 5.34).
            let start = p.startMinute
            let e = Entry(kind: kind, title: title, day: day, startMinute: start,
                          durationMinutes: p.durationMinutes ?? (start == nil ? nil : CaptureDefaults.eventDuration),
                          isAnytime: kind != .note && day == nil, state: .filed)
            e.body = p.detail ?? ""
            e.repeatRule = p.repeatRule
            e.topic = p.topic
            e.project = projects.first { $0.title == p.project }
            e.people = people.named(p.people)
            e.sortOrder = Date().timeIntervalSinceReferenceDate
            context.insert(e)
            created.append(e)
            summary.filed += 1
            let what = kind == .note ? "a note" : kind == .event ? "an event" : "a task"
            created.append(record(.filed, what: "Filed “\(e.title)” as \(what)",
                                  why: Self.why(for: p, rule: rule, heading: nil, today: today), target: e.id))
        }
        try? context.save()
        let undo = Undo(summary.label) { [self] in
            for e in created.reversed() { self.context.delete(e) }
            for r in reverts.reversed() { r() }
            try? self.context.save()
        }
        return (summary, undo)
    }
}
