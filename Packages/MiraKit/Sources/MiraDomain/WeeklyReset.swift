import Foundation
import SwiftData
import MiraCore
import MiraModel

/// What the weekly reset's first step shows: the week so far, counted from her data.
public struct WeekLookBack: Equatable, Sendable {
    public var done: Int
    public var habitsOnPace: Int
    public var pages: Int
    /// Each day so far that has a mood: the day, its value (1 to 5) and the word.
    public var moods: [Mood]

    public struct Mood: Equatable, Sendable {
        public var day: LocalDay
        public var value: Double
        public var label: String?
    }
}

extension Queries {
    public func lookBack(today: LocalDay, weekStart: Weekday = .monday) -> WeekLookBack {
        let start = today.startOfWeek(weekStart)
        let days = (0...start.days(until: today)).map { start.adding(days: $0) }
        let from = start.date()
        let doneEntries = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate {
            $0.deletedAt == nil && $0.doneAt != nil
        }))) ?? []
        let done = doneEntries.filter { ($0.doneAt ?? .distantPast) >= from }.count
        let onPace = habits().filter { !$0.isPaused }.filter {
            stats(for: $0, today: today, weekStart: weekStart).progress >= 0.5
        }.count
        let pages = pages().filter { p in p.day.map { days.contains($0) } ?? false }.count
        let moodTracker = trackers().first { $0.kind == .mood }
        let moods = days.compactMap { d -> WeekLookBack.Mood? in
            guard let log = moodTracker?.latest(on: d) else { return nil }
            return WeekLookBack.Mood(day: d, value: log.value, label: log.label)
        }
        return WeekLookBack(done: done, habitsOnPace: onPace, pages: pages, moods: moods)
    }

    /// Tasks from this week, up to today, that aren't done: the reset's "Move what's open".
    /// Repeats are left out; they come back on their own.
    public func openThisWeek(today: LocalDay, weekStart: Weekday = .monday) -> [Entry] {
        let start = today.startOfWeek(weekStart).iso
        let end = today.iso
        let all = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate {
            $0.deletedAt == nil && $0.dayISO != nil
        }))) ?? []
        return all.filter {
            guard let iso = $0.dayISO else { return false }
            return iso >= start && iso <= end && $0.kind == .task && !$0.isDone && !$0.isRepeating
                && $0.state == .filed && $0.status != .letGo
        }
        .sorted { ($0.dayISO ?? "", $0.title) < ($1.dayISO ?? "", $1.title) }
    }
}

extension Commands {
    /// Keeps the reset's "what worked, what didn't" line as a note under "Weekly reset".
    public func keepLookBack(_ line: String, week start: LocalDay) throws -> Undo {
        let title = "Week of \(Labels.shortMonthName(start.month)) \(start.day)"
        let (_, undo) = try addNote(title: title, body: line, topic: "Weekly reset")
        return Undo("Kept in Notes · \(title)", revert: undo.revert)
    }
}

extension Queries {
    /// Deadlines and birthdays for the Ahead timeline. Calendar plans are added by the view,
    /// which reads the device calendars.
    public func ahead(today: LocalDay) -> [AheadItem] {
        let end = today.adding(days: Ahead.days)
        var out: [AheadItem] = deadlines(in: today...end).map { d in
            // "Must be done by" is said where it is; "Aim for" is the dashed ring, as in Due (UI review 16).
            let kind: String? = DeadlineWords.kind(hard: d.kind == .hard)
            let sub = [kind, d.milestone == nil ? nil : d.project.title].compactMap { $0 }.joined(separator: " · ")
            return AheadItem(id: "dl-\(d.id)", day: d.day, title: d.title, kind: d.kind == .hard ? .hard : .soft, detail: sub, opens: .project(d.project.id))
        }
        for p in people(today: today) {
            guard let b = p.birthday else { continue }
            var day = b.next(onOrAfter: today)
            while day <= end {
                out.append(AheadItem(id: "bd-\(p.id)-\(day.iso)", day: day, title: "\(p.name.withoutLeadingEmoji)’s birthday", kind: .birthday, detail: "Birthdays", opens: .person(p.id)))
                day = b.next(onOrAfter: day.adding(days: 1))
            }
        }
        out += datedTasksAhead(after: today, through: end)
        return out
    }

    /// Open tasks with a day after today, through the timeline's end (next year's too), so Ahead
    /// isn't "Nothing coming up yet" while dated tasks exist (build 14, 5.49). Repeating ones are
    /// left out: they come round on their own and would fill the year.
    func datedTasksAhead(after today: LocalDay, through end: LocalDay) -> [AheadItem] {
        let from = today.iso, to = end.iso
        let all = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate {
            $0.deletedAt == nil && $0.dayISO != nil
        }))) ?? []
        return all.compactMap { (e: Entry) -> AheadItem? in
            guard let iso = e.dayISO, iso > from, iso <= to, let day = e.day,
                  e.kind == .task, e.state == .filed, !e.isDone, !e.isRepeating, e.status != .letGo,
                  e.project?.deletedAt == nil, e.project?.status != .done else { return nil }
            return AheadItem(id: "task-\(e.id)", day: day, title: e.title, kind: .task, detail: e.project?.title ?? "", opens: .entry(e.id))
        }
    }
}
