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
    /// Puts a project in focus or takes it out, from the weekly reset.
    public func setFocus(_ project: Project, _ focus: Bool) -> Undo {
        let undo = update(project) { $0.isFocus = focus }
        return Undo(focus ? "\(project.title) · in focus" : "\(project.title) · not in focus", revert: undo.revert)
    }

    /// Keeps the reset's "what worked, what didn't" line as a note under "Weekly reset".
    public func keepLookBack(_ line: String, week start: LocalDay) throws -> Undo {
        let title = "Week of \(Labels.shortMonthName(start.month)) \(start.day)"
        let (_, undo) = try addNote(title: title, body: line, topic: "Weekly reset")
        return Undo("Kept in Notes · \(title)", revert: undo.revert)
    }
}
