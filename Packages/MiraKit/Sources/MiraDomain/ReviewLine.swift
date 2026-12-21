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
    /// She has changed something on this row.
    public private(set) var touched = false
    /// For voice and photo: the day it was captured for, where an event with no day goes. Nil for
    /// a notebook page.
    public let capturedOn: LocalDay?

    public init(_ line: LineToFile, capturedOn: LocalDay? = nil) {
        self.line = line
        self.text = line.parsed.source
        self.choice = Self.guess(line)
        self.capturedOn = capturedOn
    }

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

    /// Voice and photo events always have a day, as in Add and the Inbox.
    public var canBeAnytime: Bool { !(choice == .event && capturedOn != nil) }

    /// The row's day: hers if she picked one, else what Mira read (nil is Anytime).
    public var day: LocalDay? {
        let d = pickedDay ?? (line.parsed.isAnytime ? nil : line.parsed.day)
        return d ?? (canBeAnytime ? nil : capturedOn)
    }

    public var project: String? { pickedProject ?? line.parsed.project }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: Her changes

    public mutating func toggle() { include.toggle(); touched = true }

    public mutating func choose(_ c: Choice) { choice = c; choiceSet = true; touched = true }

    public mutating func pick(day: LocalDay?) { pickedDay = .some(day); touched = true }

    public mutating func pick(project: String?) { pickedProject = .some(project); touched = true }

    /// Her words win: they are read again for the day, time and project, and Mira's guess of what
    /// it is, unless she has already picked one. `read` is how this place reads a line; nil keeps
    /// the words as they are.
    public mutating func reword(_ new: String, read: (String) -> ParsedLine?) {
        guard new != text else { return }
        text = new
        touched = true
        guard !trimmed.isEmpty, trimmed != line.parsed.source, !detailed, let p = read(trimmed) else { return }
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
        detailed = true
        choose(.event)
    }

    // MARK: Filing

    /// The line as she left it, ready to file; nil when it's unticked or empty. `allToInbox`
    /// sends every line with words, ticked or not, to wait there.
    public func resolved(allToInbox: Bool = false) -> LineToFile? {
        guard allToInbox || include, !trimmed.isEmpty else { return nil }
        var l = line
        if l.parsed.source != trimmed {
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
        if choice == .event, l.parsed.day == nil, let capturedOn {
            l.parsed.day = capturedOn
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
        if let picked = pickedDay {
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
    }
}

extension Queries {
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
