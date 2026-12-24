import Foundation
import MiraCore
import MiraModel
import MiraParse

// Accept files what Mira's guess says (recheck N2): a line guessed "event · Sat 2 PM" goes on
// Saturday at 2 PM, "task · January" on Jan 1, not to Anytime because the line itself had no day.

extension Commands {
    /// What a guess says: its kind, and the day, time and project in its words ("event · Sat 2 PM
    /// · social club"). Nil for no guess or an unreadable line.
    func readGuess(_ guess: String?, today: LocalDay, now: Int, projects: [Project]) -> (kind: EntryKind?, day: LocalDay?, start: Int?, project: Project?)? {
        guard let guess, !guess.isEmpty, guess != "illegible" else { return nil }
        let parts = guess.components(separatedBy: " · ").map { $0.trimmingCharacters(in: .whitespaces) }
        let kind: EntryKind? = switch parts.first?.lowercased() {
        case "event": .event
        case "note": .note
        case "task": .task
        default: nil
        }
        var day: LocalDay?, start: Int?, project: Project?, weekday: LocalDay?
        for part in parts.dropFirst() {
            if let p = projects.first(where: { $0.title.lowercased() == part.lowercased() }) { project = p; continue }
            let read = RuleParser.parse(part, context: ParseContext(pageDay: today))
            if read.day != nil || read.startMinute != nil {
                weekday = Self.weekdayDay(in: part, today: today) ?? weekday
                day = weekday ?? read.day ?? day
                start = read.startMinute ?? start
            }
        }
        // A weekday means the next one: today only while its time is still ahead (an event with
        // no time counts as noon), else a week on. Never a day already gone.
        if let d = day, d == today, weekday == today {
            let at = start ?? (kind == .event ? CaptureDefaults.eventStartMinute : nil)
            if let at, at <= now { day = today.adding(days: 7) }
        }
        return (kind, day, start, project)
    }

    /// The day a weekday word in a guess means: the next such day, today included ("Sat",
    /// "saturday", "Sat 2 PM"). Nil when the part names no weekday, or says "next".
    static func weekdayDay(in part: String, today: LocalDay) -> LocalDay? {
        let words = part.lowercased().split { !$0.isLetter }.map(String.init)
        if words.contains("next") { return nil }
        let names: [(Weekday, [String])] = [
            (.monday, ["mon", "monday"]), (.tuesday, ["tue", "tues", "tuesday"]),
            (.wednesday, ["wed", "wednesday"]), (.thursday, ["thu", "thur", "thurs", "thursday"]),
            (.friday, ["fri", "friday"]), (.saturday, ["sat", "saturday"]), (.sunday, ["sun", "sunday"])]
        guard let wd = names.first(where: { n in words.contains { n.1.contains($0) } })?.0 else { return nil }
        return today.adding(days: (wd.rawValue - today.weekday.rawValue + 7) % 7)
    }

    /// What Filed today says an Inbox line became, in the notebook's words: "event · Sat 2 PM",
    /// "task · social club", "task · anytime", "note".
    public func filedTo(_ entry: Entry) -> String {
        let today = today()
        switch entry.kind {
        case .note:
            return ["note", entry.topic ?? entry.project?.title].compactMap { $0 }.joined(separator: " · ")
        case .task, .event:
            var parts = [entry.kind == .event ? "event" : "task"]
            if entry.isAnytime && entry.project == nil { parts.append("anytime") }
            if let d = entry.day, !entry.isAnytime {
                var when = d == today ? "today" : Self.shortDay(d, today: today)
                if let m = entry.startMinute { when += " " + Labels.time(minute: m) }
                parts.append(when)
            }
            if let p = entry.project { parts.append(p.title) }
            return parts.joined(separator: " · ")
        default:
            return place(of: entry)
        }
    }

    /// Accept: the line takes its guess where it says nothing itself (no day, no time, no
    /// project), then it's filed. One Undo puts it back as it was.
    public func accept(_ entry: Entry) -> Undo {
        let before = (entry.kind, entry.dayISO, entry.startMinute, entry.durationMinutes, entry.isAnytime, entry.project)
        if let g = readGuess(entry.suggestion, today: today(), now: minuteNow(), projects: Queries(context).projects()) {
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
            // An event always has a day: today unless the guess said. With no time it's all day
            // (build 14, 5.34).
            if entry.kind == .event {
                if entry.day == nil { entry.day = today(); entry.isAnytime = false }
                if entry.startMinute == nil { entry.durationMinutes = nil }
                else if entry.durationMinutes == nil { entry.durationMinutes = CaptureDefaults.eventDuration }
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
