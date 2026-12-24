import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// Reads the shared store for the widgets. Every count, streak and progress comes from
/// `Queries`, fresh each time a timeline is made; nothing is cached between timelines.
@MainActor
struct WidgetReader {
    let q: Queries
    let today: LocalDay
    let weekStart: Weekday
    /// Today's Health and calendar readings, as the app last read them for Today's tiles.
    let readings: [UUID: Double]
    /// The device calendars she switched on, read the way Today reads them (architect 8). The
    /// widget shares the app's calendar permission; with none, there are no events.
    private let calendars: VisibleCalendarSource

    init() {
        let prefs = Preferences.load()
        prefs.applyPalette()
        let commands = SharedStore.commands
        Queries.savedWeekStart = prefs.weekStart
        let queries = Queries(commands.context, weekStart: prefs.weekStart)
        q = queries
        today = commands.today()
        weekStart = prefs.weekStart
        readings = TrackerReadings.load(day: today.iso)
        calendars = VisibleCalendarSource(EventKitCalendarSource())
        calendars.shown = { queries.shownCalendarIDs() }
    }

    private func events(from start: LocalDay, through end: LocalDay) -> [CalendarEvent] {
        calendars.hasAccess ? calendars.events(from: start, through: end) : []
    }

    /// A day as Today's Schedule draws it: Mira's items, routines and device events, merged by
    /// the one `timeline(on:events:)` (architect 8). Work bands and all-day bars stay off.
    private func lines(on day: LocalDay, events: [CalendarEvent]) -> [TimelineLine] {
        q.timeline(on: day, events: events.filter { $0.covers(day) }).lines.filter { !$0.isBand }
    }

    /// A countdown's look, in the same words as Today (DayCount): "3 days to go", "Today",
    /// then "Passed" and "Dec 1 · 3 days ago", never "3 days until" once the date has passed.
    static func countdown(_ day: LocalDay?, since: Bool, today: LocalDay, title: String) -> TrackerSnap.Look {
        let words = DayCount.words(day, since: since, today: today)
        return .countdown(big: words.big, line: words.line, title: title)
    }

    // MARK: Today

    func todaySnap(trackerIDs: [String]? = nil, trackerLimit: Int = 4) -> TodaySnap {
        let day = lines(on: today, events: events(from: today, through: today))
        let schedule = day.filter { $0.start != nil }.map(row)
        // The same tasks as Today's tasks card (`taskCount(on:scope: .untimed)`): a timed task
        // is in the schedule, never counted twice (architect 7).
        // A repeating task (.loop) is a task too: it was left off the widget.
        let tasks = day.filter { ($0.kind == .task || $0.kind == .loop) && $0.start == nil && $0.item != nil }.map(row).sorted { !$0.done && $1.done }
        // Then what's still open from earlier days (build 13, "From earlier"), after today's own.
        let earlier = q.earlierOpen(before: today).map { i in
            TodaySnap.Row(id: i.entry.id.uuidString, title: i.title, start: nil, end: nil, isEvent: false, done: false,
                          note: nil, repeats: i.isOccurrence)
        }
        return TodaySnap(day: today, sky: SkyShare.line(day: today.iso), schedule: schedule, tasks: tasks + earlier,
                         habits: habitsSnap().rows, trackers: trackers(trackerIDs, limit: trackerLimit))
    }

    private func row(_ l: TimelineLine) -> TodaySnap.Row {
        let note = l.item?.entry.sourceLine?.mark.trimmingCharacters(in: .whitespacesAndNewlines)
        // A Mira item keeps its own id, so a tick on the widget finds it.
        return TodaySnap.Row(id: l.item?.entry.id.uuidString ?? l.id, title: l.title, start: l.start,
                             end: l.start.map { _ in l.end },
                             isEvent: l.kind == .event, done: l.done,
                             note: note?.isEmpty == false ? note : nil, repeats: l.kind == .loop)
    }

    // MARK: Habits

    func habitsSnap() -> HabitsSnap {
        let rows = q.habitsDue(on: today).map { h -> HabitsSnap.Row in
            let s = q.stats(for: h, today: today, weekStart: weekStart)
            // The same sub-line as Today's habit card.
            var note: String?
            if case .amountPerDay(let goal) = h.rhythm {
                let unit = h.unit.map { " \($0)" } ?? ""
                let left = goal - s.todayValue
                note = goal >= 1000 && left > 0 ? "\(Int(left).formatted())\(unit) to go"
                    : "\(Int(s.todayValue).formatted()) of \(Int(goal).formatted())\(unit)"
            } else if case .timesPerWeek(let n) = h.rhythm {
                note = "\(s.countThisWeek) of \(n) this week"
            } else if s.streak >= 2 {
                note = "\(s.streak) \(s.streakUnit == .week ? "weeks" : "days")"
            }
            return HabitsSnap.Row(id: h.id.uuidString, title: h.title, done: s.isDoneToday, note: note,
                                  takesTap: h.source == .manual)
        }
        return HabitsSnap(rows: rows)
    }

    // MARK: Trackers

    /// The trackers she picked, in her order; with none picked, the first few in Today's order.
    func trackers(_ ids: [String]?, limit: Int) -> [TrackerSnap] {
        let all = q.trackers()
        let picked: [Tracker]
        if let ids, !ids.isEmpty {
            picked = ids.compactMap { id in all.first { $0.id.uuidString == id } }
        } else {
            picked = all
        }
        return picked.prefix(limit).map(snap)
    }

    func snap(_ t: Tracker) -> TrackerSnap {
        let c = t.config
        // The same number as Today's tile (one query): a running total counts from its start.
        var value = q.shownValue(of: t, on: today)
        let weekDays = (0..<7).map { today.startOfWeek(weekStart).adding(days: $0) }
        var week: [Double?] = weekDays.map { $0 <= today ? t.total(on: $0) : nil }
        var weekMoods: [String?] = Array(repeating: nil, count: 7)
        var goal = t.goal
        var unit = t.unit
        var step: Double = 1
        var stepLabel = "+1"
        let look: TrackerSnap.Look
        var tint = TrackerTint.accent
        var button = t.takesManualLogs

        if t.kind == .mood || (c.resolvedMode == .check && c.check == .faces) {
            let log = t.latest(on: today)
            look = .mood(mood: Mood.forLabel(log?.label)?.id, loggedAt: log?.createdAt)
            weekMoods = weekDays.map { $0 <= today ? Mood.forLabel(t.latest(on: $0)?.label)?.id : nil }
            week = weekDays.map { d in d <= today ? t.latest(on: d).map(\.value) : nil }
            tint = .mood
            button = false
        } else if c.resolvedMode == .number, c.number == .until || c.number == .since {
            let day = c.day ?? t.targetDay
            button = false
            look = Self.countdown(day, since: c.number == .since, today: today, title: t.name)
        } else if c.resolvedMode == .thing {
            look = .thing(thing(t))
            if case .thing(let th) = look {
                goal = th.total
                unit = th.unit
                step = th.isYes ? 1 : (ThingUnit.of(c.itemType ?? .book) == ThingUnit.of(.book) ? 10 : 1)
                stepLabel = th.isYes ? (ThingUnit.of(c.itemType ?? .other).prompt.prefix(1).uppercased() + ThingUnit.of(c.itemType ?? .other).prompt.dropFirst())
                    : "+\(Int(step)) \(step == 1 && th.unit.hasSuffix("s") ? String(th.unit.dropLast()) : th.unit)"
            }
        } else if let source = t.readOnlySource {
            look = .health(source: source == .health ? "Apple Health" : "your calendar")
            button = false
            // The same reading as Today's tile: Health and calendar values are read by the
            // app and shared, never stored as logs (review 1).
            value = readings[t.id] ?? 0
            if t.kind == .steps { goal = goal ?? 15_000 }
            if t.kind == .sleep { goal = goal ?? 8 }
            if t.kind == .mindful { goal = goal ?? 20 }
            tint = t.kind == .sleep ? .sleep : t.kind == .mindful ? .mindful : .steps
        } else if c.resolvedMode == .words || c.resolvedMode == .place {
            look = .words(c.words ?? c.place ?? t.name)
            button = false
        } else if c.resolvedMode == .check && c.check == .scale {
            look = .number
            goal = 5
            button = false
        } else if c.resolvedMode == .check && c.check == .yesNo {
            look = .check
            stepLabel = "Done today"
            // The latest answer counts, as on Today: Yes then No reads as No (architect 5).
            value = q.answer(t, on: today) ?? 0
            week = weekDays.map { d in d <= today ? (q.answer(t, on: d) ?? 0) : nil }
        } else {
            look = .number
            if t.kind == .water { tint = .water; goal = goal ?? 8; unit = unit ?? "glasses" }
            if t.kind == .mindful { tint = .mindful; step = 2 }
            if t.kind == .sleep { tint = .sleep }
            let u = unit ?? ""
            let one = Self.singular(u)
            stepLabel = "+\(Labels.number(step))\(u.isEmpty ? "" : " " + (step == 1 ? one : u))"
        }
        return TrackerSnap(id: t.id.uuidString, name: t.name, look: look, value: value, goal: goal, unit: unit,
                           step: step, stepLabel: stepLabel, showsButton: button, week: week, weekMoods: weekMoods, tint: tint)
    }

    /// "glass" for "glasses", "page" for "pages", "km" for "km".
    static func singular(_ u: String) -> String {
        for end in ["sses", "ches", "shes", "xes"] where u.hasSuffix(end) { return String(u.dropLast(2)) }
        return u.hasSuffix("s") ? String(u.dropLast()) : u
    }

    private func thing(_ t: Tracker) -> ThingSnap {
        let copy = q.thing(of: t)
        let item = q.item(of: t)
        let type = copy?.type ?? t.config.itemType ?? (t.kind == .reading ? .book : .show)
        let unit = ThingUnit.of(type)
        let reached = q.reached(t, through: today)
        let total = copy?.total
        let u = unit.unit ?? ""
        let one = u == "pages" ? "page" : u.hasSuffix("s") ? String(u.dropLast()) : u
        let line: String
        if unit.isYes {
            // This week's days, the same count as Today's tile (not all-time; review 7).
            let week = Set((0..<7).map { today.startOfWeek(weekStart).adding(days: $0).iso })
            let days = Set(q.itemLogs(t).map(\.dayISO)).intersection(week).count
            line = q.loggedThing(t, on: today) ? "\(unit.prompt) ✓" : days > 0 ? "\(days) \(days == 1 ? "day" : "days") this week" : ""
        } else {
            // The same words as Today's tile (Q25).
            line = WhereStopped.progressLine(type: type, reached: reached, total: total)
        }
        var last: String?
        if !unit.isYes, let l = q.lastDayLogged(t, before: today), l.amount > 0 {
            let when = l.day == today.adding(days: -1) ? "yesterday" : "on \(l.day.weekday.fullName)"
            last = "\(Int(l.amount)) \(l.amount == 1 ? one : u) \(when)"
        }
        let kind: String = switch type {
        case .book, .manga: "Reading"
        case .game: "Playing"
        case .podcast, .audiobook, .music: "Listening"
        case .show, .anime, .film: "Watching"
        default: t.name
        }
        return ThingSnap(kindLabel: kind, title: copy?.title ?? t.name, reached: reached, total: total, unit: u,
                         line: line, lastLine: last, cover: PhotoShrink.thumbnail(item?.photo), isYes: unit.isYes,
                         loggedToday: q.loggedThing(t, on: today), asksToFinish: q.asksToFinish(t, through: today),
                         finished: item?.isDone == true)
    }

    /// A pencil line about the trackers this week, from the noticing rules, or a mood run.
    func trackerPencil(_ trackers: [TrackerSnap]) -> String? {
        if let mood = trackers.first(where: { if case .mood = $0.look { return true } else { return false } }) {
            let ids = mood.weekMoods.compactMap { $0 }
            if let last = ids.last {
                var run = 0
                for id in mood.weekMoods.compactMap({ $0 }).reversed() { if id == last { run += 1 } else { break } }
                if run >= 2, let m = Mood.named(last) { return "\(m.label.lowercased()) \(run) days running" }
            }
        }
        return q.noticed(today: today, weekStart: weekStart)?.text
    }

    // MARK: Week

    func weekSnap() -> WeekSnap {
        let all = events(from: today, through: today.adding(days: 6))
        let days = (0..<7).map { today.adding(days: $0) }.map { d -> WeekSnap.Day in
            let items = lines(on: d, events: all).filter { !($0.done && $0.kind == .task) }
            guard let first = items.first else { return WeekSnap.Day(day: d, first: nil, sub: nil) }
            let firstLine = (first.start.map { Labels.time(minute: $0) + " " } ?? "") + first.title
            let rest = items.dropFirst()
            let events = rest.filter { $0.kind == .event }.count
            let tasks = rest.filter { $0.kind == .task }.count
            var parts: [String] = []
            if events > 0 { parts.append("\(events) more \(events == 1 ? "event" : "events")") }
            if tasks > 0 { parts.append("\(tasks) \(tasks == 1 ? "task" : "tasks")") }
            let sub = parts.isEmpty ? nil : "then " + parts.joined(separator: " · ")
            return WeekSnap.Day(day: d, first: firstLine, sub: sub)
        }
        return WeekSnap(today: today, days: days)
    }

    // MARK: Month

    func monthSnap() -> MonthSnap {
        let first = today.firstOfMonth
        let count = LocalDay.daysIn(month: today.month, year: today.year)
        let all = events(from: first, through: max(first.adding(days: count - 1), today.adding(days: 45)))
        let mood = q.trackers().first { $0.kind == .mood || ($0.config.resolvedMode == .check && $0.config.check == .faces) }
        let cells = (0..<count).map { i -> MonthSnap.Cell in
            let d = first.adding(days: i)
            let m = d <= today ? mood.flatMap { Mood.forLabel($0.latest(on: d)?.label)?.id } : nil
            let planned = d > today && !lines(on: d, events: all).isEmpty
            return MonthSnap.Cell(day: d, mood: m, planned: planned)
        }
        // The next three dated things: events (or the day's first item) and countdowns,
        // merged and sorted by day before taking three, so a near countdown is never dropped.
        var dated: [(day: LocalDay, minute: Int, coming: MonthSnap.Coming)] = []
        var d = today.adding(days: 1)
        while dated.count < 3, d <= today.adding(days: 45) {
            let items = lines(on: d, events: all)
            if let e = items.first(where: { $0.kind == .event }) ?? items.first {
                dated.append((d, e.start ?? 0, .init(title: "\(d.weekday.short) \(d.day) · \(e.title)",
                                                    sub: e.start.map { Labels.time(minute: $0) })))
            }
            d = d.adding(days: 1)
        }
        for t in q.trackers() where t.config.number == .until || t.kind == .countdown {
            guard let day = t.config.day ?? t.targetDay, day > today, day <= today.adding(days: 45) else { continue }
            // In the same words as the countdown's tile (DayCount).
            let words = DayCount.words(day, since: false, today: today)
            dated.append((day, -1, .init(title: "\(day.weekday.short) \(day.day) · \(t.name)", sub: "\(words.big) \(words.line)")))
        }
        let coming = dated.sorted { ($0.day, $0.minute) < ($1.day, $1.minute) }.prefix(3).map(\.coming)
        return MonthSnap(today: today, weekStart: weekStart, cells: cells, coming: Array(coming),
                         pencil: moodPencil(cells), hasMoodTracker: mood != nil)
    }

    /// "mostly calm this month": only when one face is most of the days logged.
    private func moodPencil(_ cells: [MonthSnap.Cell]) -> String? {
        let ids = cells.compactMap(\.mood)
        guard ids.count >= 5 else { return nil }
        let counts = Dictionary(grouping: ids, by: { $0 }).mapValues(\.count)
        guard let top = counts.max(by: { $0.value < $1.value }), Double(top.value) / Double(ids.count) >= 0.4,
              let m = Mood.named(top.key) else { return nil }
        return "mostly \(m.label.lowercased()) this month"
    }

    // MARK: Project, notebook, inbox, noticed

    func projectSnap(id: String?) -> ProjectSnap? {
        let all = q.projects().filter { $0.status != .done }
        guard let p = id.flatMap({ id in q.projects().first { $0.id.uuidString == id } }) ?? q.focusProjects().first ?? all.first
        else { return nil }
        let prog = q.progress(of: p)
        return ProjectSnap(id: p.id.uuidString, area: p.area?.name, title: p.title, done: prog.done, total: prog.total,
                           next: q.nextTask(of: p)?.title ?? prog.nextStep, words: prog.words, fraction: prog.fraction)
    }

    func notebookSnap() -> NotebookSnap {
        guard let page = q.page(on: today) else { return NotebookSnap(day: today, lines: []) }
        var lines = page.shownLines.map(\.text).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        if lines.isEmpty, let typed = page.typedText {
            lines = typed.split(separator: "\n").map(String.init).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        }
        return NotebookSnap(day: today, lines: Array(lines.suffix(3)))
    }

    func inboxSnap() -> InboxSnap {
        let all = q.inbox()
        let fromPage = all.filter { $0.sourceLine != nil }.count
        return InboxSnap(count: all.count, fromPage: fromPage, other: all.count - fromPage)
    }

    func noticedSnap() -> NoticedSnap? {
        q.noticed(today: today, weekStart: weekStart).map { NoticedSnap(kind: $0.kind.label, text: $0.text) }
    }
}
