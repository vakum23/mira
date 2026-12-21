import Foundation
import MiraCore
import MiraModel
import MiraDomain
import SwiftData

/// One line on a day's timeline: a Mira item, a calendar event or a routine with a time.
public struct TimelineLine: Identifiable {
    public enum Kind: Equatable, Sendable { case event, task, loop, routine }
    /// The item's id, "cal-<occurrence>" for a calendar event, "routine-<id>" for a routine.
    public let id: String
    public let title: String
    /// The project, the first line of the note, or the calendar's name.
    public var sub: String?
    /// Minutes after midnight, or nil for an untimed task or a Mira event with no time.
    public let start: Int?
    public let duration: Int
    public let kind: Kind
    public var done = false
    /// A long block such as "work from home, 9 to 5": the work band, not a block or an event.
    public var isBand = false
    public var repeats = false
    public var item: DayItem?
    public var event: CalendarEvent?
    public var routine: Routine?
    /// For a routine: steps done and steps in all.
    public var steps: (done: Int, total: Int)?
    public var end: Int { (start ?? 0) + duration }
}

/// "What's on a day", worked out once (calendar review, architect 1). Today's Schedule, its
/// counts and Close out, Plan my day, every Calendar view and the widgets read this, so a day
/// never shows one thing on one screen and another elsewhere.
public struct DayTimeline {
    public let day: LocalDay
    /// Every Mira item (not notes), timed calendar event and timed routine, in time order;
    /// untimed lines first.
    public var lines: [TimelineLine]
    /// Single-day all-day calendar events: a plain chip in the day strip and the all-day row.
    public var allDay: [CalendarEvent]
    /// Multi-day events running over this day: a bar across the days.
    public var spans: [CalendarEvent]

    /// Timed lines drawn as blocks (not bands).
    public var blocks: [TimelineLine] { lines.filter { $0.start != nil && !$0.isBand } }
    /// The work band and other long blocks.
    public var bands: [TimelineLine] { lines.filter(\.isBand) }
    /// Tasks and Mira events with no time.
    public var untimed: [TimelineLine] { lines.filter { $0.start == nil } }
    /// The events the headers count: timed blocks that are events.
    public var events: [TimelineLine] { blocks.filter { $0.kind == .event } }
}

/// The timeline's rules, in one place.
public enum TimelineRules {
    /// A block this long or longer is a band ("work from home, 9 to 5").
    public static let bandMinutes = 240
    /// How long something with no length is: an event an hour, anything else half an hour.
    public static func duration(_ minutes: Int?, isEvent: Bool) -> Int {
        minutes ?? (isEvent ? CaptureDefaults.eventDuration : 30)
    }
    /// The days after its first an event runs on. Only an all-day event or one that lasts a day
    /// or more spans days: 11 PM to 1 AM is a timed block on its first day (architect 2).
    public static func extraDays(firstDay: LocalDay, lastDay: LocalDay, isAllDay: Bool, minutes: Int) -> Int {
        guard isAllDay || minutes >= 24 * 60 else { return 0 }
        return max(0, firstDay.days(until: lastDay))
    }
}

extension Queries {
    /// The day's timeline. `events` is what the visible calendars hold around that day (already
    /// filtered by the calendar switches); a calendar event an entry is linked to shows once, as
    /// the entry.
    public func timeline(on day: LocalDay, events: [CalendarEvent]) -> DayTimeline {
        timeline(on: day, items: items(on: day), routines: routineProgress(on: day), events: events)
    }

    /// The timeline of every day in a range, read with one fetch for the range (architect 4):
    /// what the week grid, the month grid and the year read.
    public func timelines(in range: ClosedRange<LocalDay>, events: [CalendarEvent]) -> [LocalDay: DayTimeline] {
        let all = items(in: range)
        let routines = routines()
        // Steps ticked each day, read once (two records for a day count together, as dayRecord folds them).
        let lo = range.lowerBound.iso, hi = range.upperBound.iso
        let records = (try? context.fetch(FetchDescriptor<DayRecord>(predicate: #Predicate {
            $0.deletedAt == nil && $0.dayISO >= lo && $0.dayISO <= hi
        }))) ?? []
        var ticked: [String: Set<String>] = [:]
        for r in records { ticked[r.dayISO, default: []].formUnion(r.doneStepIDs) }
        var out: [LocalDay: DayTimeline] = [:]
        for (day, items) in all {
            let ids = ticked[day.iso] ?? []
            let progress = routines.map { r in (routine: r, done: r.steps.filter { ids.contains($0.id.uuidString) }.count, total: r.steps.count) }
            out[day] = timeline(on: day, items: items, routines: progress, events: events)
        }
        return out
    }

    private func timeline(on day: LocalDay, items all: [DayItem], routines: [(routine: Routine, done: Int, total: Int)],
                          events: [CalendarEvent]) -> DayTimeline {
        let items = all.filter { $0.kind != .note }
        var lines: [TimelineLine] = items.map { i in
            let kind: TimelineLine.Kind = i.kind == .event ? .event : i.isOccurrence ? .loop : .task
            var sub = i.entry.project.map { $0.title.withoutEmoji(sharedWith: i.title) }
            if sub == nil, !i.entry.body.isEmpty { sub = i.entry.body.components(separatedBy: "\n").first }
            let d = TimelineRules.duration(i.durationMinutes, isEvent: i.kind == .event)
            return TimelineLine(id: i.id, title: i.title.emojiSpaced, sub: sub, start: i.startMinute, duration: d, kind: kind,
                                done: i.isDone, isBand: i.startMinute != nil && d >= TimelineRules.bandMinutes,
                                repeats: i.isOccurrence, item: i)
        }
        let linked = Set(items.compactMap { $0.entry.calendarItemID })
        var allDay: [CalendarEvent] = []
        var spans: [CalendarEvent] = []
        for e in events where e.covers(day) && !linked.contains(e.itemID) {
            if e.extraDays > 0 { spans.append(e); continue }
            guard let start = e.startMinute else { allDay.append(e); continue }
            let d = TimelineRules.duration(e.durationMinutes, isEvent: true)
            lines.append(TimelineLine(id: "cal-\(e.id)", title: e.title.emojiSpaced, sub: e.calendarTitle, start: start, duration: d,
                                      kind: .event, isBand: d >= TimelineRules.bandMinutes, repeats: e.repeats, event: e))
        }
        for r in routines {
            guard let t = r.routine.timeMinute else { continue }
            lines.append(TimelineLine(id: "routine-\(r.routine.id)", title: r.routine.title.emojiSpaced,
                                      sub: r.total == 0 ? nil : r.done == 0 ? "\(r.total) steps" : "\(r.done) of \(r.total) steps",
                                      start: t, duration: max(15, r.total * 10), kind: .routine,
                                      done: r.total > 0 && r.done == r.total, routine: r.routine, steps: (r.done, r.total)))
        }
        lines.sort { a, b in
            switch (a.start, b.start) {
            case let (x?, y?): return x != y ? x < y : a.title.localizedStandardCompare(b.title) == .orderedAscending
            case (nil, _?): return true
            case (_?, nil): return false
            default: return a.title.localizedStandardCompare(b.title) == .orderedAscending
            }
        }
        return DayTimeline(day: day, lines: lines, allDay: allDay.sorted { $0.title < $1.title },
                           spans: spans.sorted { $0.day < $1.day })
    }
}
