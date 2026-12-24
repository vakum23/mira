import Foundation
import MiraCore
import MiraModel
import MiraParse

/// One line Mira read, for her to check before it's added: from a notebook page, a voice note or
/// a photo of paper. She can untick it, reword it, say what it is, and pick its day and project.
public struct ReviewLine: Identifiable {
    public enum Choice: String, CaseIterable, Sendable {
        case task = "Task", event = "Event", note = "Note", habit = "Habit", inbox = "Inbox"
    }

    public let id = UUID()
    public private(set) var line: LineToFile
    public private(set) var text: String
    public private(set) var include = true
    public private(set) var choice: Choice
    private var choiceSet = false
    /// She picked a day (nil there is Anytime) or a project here; her pick wins over the words.
    private var pickedDay: LocalDay??
    private var pickedProject: String??
    /// Its details came from the event form; rewording it after that changes only the title.
    private var detailed = false
    /// She set the time here (nil there is no time).
    private var pickedTime: Int??
    /// The same words as a row above it in this review: it starts unticked, so a line written
    /// twice isn't filed twice unless she ticks it (recheck N4).
    public private(set) var sameAsAbove = false
    /// She has changed something on this row.
    public private(set) var touched = false
    /// For voice and photo: the day it was captured for, where an event with no day goes. Nil for
    /// a notebook page.
    public let capturedOn: LocalDay?
    /// For a notebook page: the page's day, where an event with no day goes (build 14, 5.33).
    public let pageDay: LocalDay?

    public init(_ line: LineToFile, capturedOn: LocalDay? = nil, pageDay: LocalDay? = nil) {
        self.line = line
        self.text = line.parsed.source
        self.choice = Self.guess(line)
        self.capturedOn = capturedOn
        self.pageDay = pageDay
    }

    /// Where an event with no day of its own goes: the day it was captured for, or the page's day.
    public var eventDay: LocalDay? { capturedOn ?? pageDay }

    static func guess(_ l: LineToFile) -> Choice {
        if l.legibility < Legibility.threshold || l.parsed.confidence < 0.7 { return .inbox }
        switch l.parsed.kind {
        case .event: return .event
        case .note: return .note
        case .habit, .mood: return .habit
        case .task: return .task
        }
    }

    /// The choices for the line: the line pop-over's four, and Habit only when Mira read a habit
    /// or a mood (for anything else it would make nothing).
    public var choices: [Choice] {
        line.parsed.kind == .habit || line.parsed.kind == .mood ? Choice.allCases : [.task, .event, .note, .inbox]
    }

    /// Ticked, with words in it: it will be added.
    public var isGoing: Bool { include && !trimmed.isEmpty }

    /// An event always has a day, from a page, a voice note or a photo, as in Add and the Inbox
    /// (build 14, 5.33: one with no day was filed as a task in Anytime).
    public var canBeAnytime: Bool { choice != .event }

    /// Her day pick as it counts for this row: "Anytime" picked while it was a task means nothing
    /// once it is an event.
    private var dayPick: LocalDay?? {
        if choice == .event, case .some(.none) = pickedDay { return nil }
        return pickedDay
    }

    /// The row's day: hers if she picked one, else what Mira read (nil is Anytime). An event with
    /// no day starts on the page's day, or the day it was captured for.
    public var day: LocalDay? {
        let d = dayPick ?? (line.parsed.isAnytime ? nil : line.parsed.day)
        return d ?? (canBeAnytime ? nil : eventDay)
    }

    public var project: String? { pickedProject ?? line.parsed.project }

    /// The time it will be filed at, as a span when she said one ("6 PM", "3 – 4 PM"); nil with
    /// no time, or once it has no day (Anytime drops the time).
    public var time: String? {
        guard let start = startMinute else { return nil }
        return Labels.timeSpan(start: start, length: line.parsed.durationMinutes)
    }

    private var trimmed: String { Self.bare(text) }

    static func bare(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: Her changes

    public mutating func toggle() { include.toggle(); touched = true }

    public mutating func choose(_ c: Choice) { choice = c; choiceSet = true; touched = true }

    public mutating func pick(day: LocalDay?) { pickedDay = .some(day); touched = true }

    public mutating func pick(project: String?) { pickedProject = .some(project); touched = true }

    public mutating func pick(time: Int?) { pickedTime = .some(time); touched = true }

    /// Marks this row as a repeat of one above it, and leaves it out until she ticks it.
    public mutating func markRepeat() { sameAsAbove = true; include = false }

    /// The rows Mira read, with repeats of an earlier row's words marked and unticked.
    public static func markingRepeats(_ rows: [ReviewLine]) -> [ReviewLine] {
        var seen = Set<String>()
        return rows.map { row in
            var row = row
            let key = bare(row.text).lowercased()
            if !key.isEmpty, !seen.insert(key).inserted { row.markRepeat() }
            return row
        }
    }

    /// The time it will be filed at, in minutes (hers if she set one); nil with no time or no day.
    public var startMinute: Int? {
        guard day != nil else { return nil }
        if let t = pickedTime { return t }
        if case .some(.none) = dayPick { return nil }
        return line.parsed.startMinute
    }

    /// Her words win: they are read again for the day, time and project, and Mira's guess of what
    /// it is, unless she has already picked one. `read` is how this place reads a line; nil keeps
    /// the words as they are.
    public mutating func reword(_ new: String, read: (String) -> ParsedLine?) {
        guard new != text else { return }
        text = new
        touched = true
        guard !trimmed.isEmpty, trimmed != Self.bare(line.parsed.source), !detailed, let p = read(trimmed) else { return }
        line.parsed = p
        // What she typed is legible, whatever the handwriting was.
        line.legibility = 1
        if !choiceSet {
            let g = Self.guess(line)
            choice = g == .inbox ? .task : g
        }
    }

    /// The event form's Done: the title, day, times, repeat and notes as she set them.
    public mutating func take(_ e: EventDraft) {
        text = e.title
        line.parsed.source = e.title
        line.parsed.title = e.title
        line.parsed.day = e.startDay
        line.parsed.isAnytime = false
        line.parsed.startMinute = e.startMinute
        line.parsed.durationMinutes = e.minutes
        line.parsed.repeatRule = e.repeatRule
        line.parsed.detail = e.notes.isEmpty ? nil : e.notes
        line.legibility = 1
        pickedDay = .some(e.startDay)
        pickedTime = .some(e.isAllDay ? nil : e.startMinute)
        detailed = true
        choose(.event)
    }

    // MARK: Filing

    /// The line as she left it, ready to file; nil when it's unticked or empty. `allToInbox`
    /// sends every line with words, ticked or not, to wait there.
    public func resolved(allToInbox: Bool = false) -> LineToFile? {
        guard allToInbox || include, !trimmed.isEmpty else { return nil }
        var l = line
        // Only words she changed and Mira couldn't read again keep every word as the title. A
        // line read with a space or a line break at its end is the same line: its date and time
        // words still leave the title.
        if Self.bare(l.parsed.source) != trimmed {
            l.parsed.source = trimmed
            l.parsed.title = trimmed
            l.legibility = 1
        }
        let choice = allToInbox ? .inbox : self.choice
        switch choice {
        case .task: l.parsed.kind = .task
        case .event: l.parsed.kind = .event
        case .note: l.parsed.kind = .note
        case .habit: if l.parsed.kind != .mood { l.parsed.kind = .habit }
        case .inbox: break
        }
        applyPicks(to: &l.parsed)
        l.review = .init(pickedKind: choiceSet || allToInbox, pickedProject: pickedProject != nil)
        // An event always has a day: the row's, which starts as the page's (build 14, 5.33).
        if choice == .event, l.parsed.day == nil || l.parsed.isAnytime, let d = day ?? eventDay {
            l.parsed.day = d
            l.parsed.isAnytime = false
        }
        // A spoken or photographed note has no day (the row only holds one in case she makes it a task).
        if l.parsed.kind == .note, capturedOn != nil { l.parsed.day = nil }
        // Her say-so is the confidence: what she set is filed, Inbox waits there.
        l.parsed.confidence = choice == .inbox ? 0 : 1
        if choice != .inbox && l.legibility < Legibility.threshold { l.legibility = 1 }
        return l
    }

    /// The day and project she picked, over what Mira read.
    private func applyPicks(to p: inout ParsedLine) {
        if let picked = dayPick {
            if let d = picked {
                if p.day != d { p.day = d; p.repeatRule = nil }
                p.isAnytime = false
            } else {
                p.day = nil
                p.startMinute = nil
                p.isAnytime = true
            }
        }
        if let picked = pickedProject { p.project = picked }
        if let picked = pickedTime, p.day != nil {
            p.startMinute = picked
            if picked == nil { p.durationMinutes = nil } else if p.durationMinutes == nil { p.durationMinutes = 60 }
        }
    }
}

extension Queries {
    /// A notebook line as Parse will file it: the way she corrected one like it before. Shown in
    /// the review row, so she can see it and change it.
    public func asLearned(_ p: ParsedLine) -> ParsedLine {
        var p = p
        guard p.kind == .task || p.kind == .event || p.kind == .note, let rule = rule(for: p.source) else { return p }
        Commands.follow(rule, on: &p, projects: projects())
        return p
    }

    /// Reads a spoken or photographed line as it will be filed, so the row she checks says what
    /// happens: filed the way she corrected one like it before, and with no day said, on the day
    /// it was captured for unless it says "anytime" or "someday".
    public func readCaptured(_ text: String, on day: LocalDay) -> ParsedLine {
        var p = RuleParser.parse(text, context: parseContext(day: day))
        guard p.kind == .task || p.kind == .event || p.kind == .note else { return p }
        if let rule = rule(for: p.source) { Commands.follow(rule, on: &p, projects: projects()) }
        p.day = CaptureDefaults.day(for: p, capturedOn: day)
        p.isAnytime = p.day == nil
        return p
    }
}
