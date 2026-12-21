import Foundation
import MiraCore
import MiraModel
import MiraParse

// Accept files what Mira's guess says (recheck N2): a line guessed "event · Sat 2 PM" goes on
// Saturday at 2 PM, "task · January" on Jan 1, not to Anytime because the line itself had no day.

extension Commands {
    /// What a guess says: its kind, and the day, time and project in its words ("event · Sat 2 PM
    /// · social club"). Nil for no guess or an unreadable line.
    func readGuess(_ guess: String?, today: LocalDay, projects: [Project]) -> (kind: EntryKind?, day: LocalDay?, start: Int?, project: Project?)? {
        guard let guess, !guess.isEmpty, guess != "illegible" else { return nil }
        let parts = guess.components(separatedBy: " · ").map { $0.trimmingCharacters(in: .whitespaces) }
        let kind: EntryKind? = switch parts.first?.lowercased() {
        case "event": .event
        case "note": .note
        case "task": .task
        default: nil
        }
        var day: LocalDay?, start: Int?, project: Project?
        for part in parts.dropFirst() {
            if let p = projects.first(where: { $0.title.lowercased() == part.lowercased() }) { project = p; continue }
            let read = RuleParser.parse(part, context: ParseContext(pageDay: today))
            if read.day != nil || read.startMinute != nil {
                day = read.day ?? day
                start = read.startMinute ?? start
            }
        }
        return (kind, day, start, project)
    }

    /// Accept: the line takes its guess where it says nothing itself (no day, no time, no
    /// project), then it's filed. One Undo puts it back as it was.
    public func accept(_ entry: Entry) -> Undo {
        let before = (entry.kind, entry.dayISO, entry.startMinute, entry.durationMinutes, entry.isAnytime, entry.project)
        if let g = readGuess(entry.suggestion, today: today(), projects: Queries(context).projects()) {
            if let k = g.kind { entry.kind = k }
            if entry.day == nil, let d = g.day, entry.kind != .note {
                entry.day = d
                entry.isAnytime = false
            }
            if entry.startMinute == nil, let s = g.start, entry.kind != .note {
                entry.startMinute = s
                if entry.day == nil { entry.day = today() }
                entry.isAnytime = false
            }
            if entry.project == nil, let p = g.project { entry.project = p }
            // An event always has a day and a time: noon today unless the guess said.
            if entry.kind == .event {
                if entry.day == nil { entry.day = today(); entry.isAnytime = false }
                if entry.startMinute == nil { entry.startMinute = CaptureDefaults.eventStartMinute }
                if entry.durationMinutes == nil { entry.durationMinutes = CaptureDefaults.eventDuration }
            } else if entry.startMinute != nil && entry.durationMinutes == nil {
                entry.durationMinutes = 60
            }
        }
        let filed = file(entry)
        return Undo(filed.message) { [self] in
            try filed.revert()
            (entry.kind, entry.dayISO, entry.startMinute, entry.durationMinutes, entry.isAnytime, entry.project) = before
            try? self.context.save()
        }
    }
}
