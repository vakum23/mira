import Foundation

/// What a nudge is for. Settings turns each kind on or off.
public enum NudgeKind: String, Codable, Sendable, CaseIterable {
    /// Before a timed item starts.
    case reminder
    /// A project with a deadline is falling behind its pace.
    case pacing
    /// Something has sat in Anytime for a while.
    case resurfacing
    /// "Mira noticed": the day's one line, as a notification too.
    case noticed
    /// "Good morning": the day's size and its first thing, at the start of the awake hours.
    case startDay
    /// "Close out the day": what got done and what can move to tomorrow, in the evening.
    case closeOut
}

/// The user's nudge settings.
public struct NudgeSettings: Codable, Equatable, Sendable {
    public var enabled: Set<NudgeKind>
    /// Quiet hours, as minutes after midnight. Start after end means overnight (10 PM to 7 AM).
    public var quietStart: Int
    public var quietEnd: Int
    /// The most nudges on one day, counting ones already shown.
    public var dailyMaximum: Int
    /// Minutes before a timed task or event.
    public var reminderLead: Int
    /// When pacing and resurfacing nudges go out, if not in quiet hours.
    public var pacingMinute: Int
    public var resurfacingMinute: Int
    /// How long an Anytime item sits untouched before Mira brings it back up.
    public var resurfaceAfterDays: Int
    /// When "Mira noticed" goes out. Optional so older settings decode; nil is 12:30 PM.
    public var noticedMinute: Int?
    /// The kinds of "Mira noticed" she turned off, by raw value. Optional so older settings decode.
    public var noticedOff: [String]?
    /// Settings › AI › Proactivity "Quiet": reminders only, whatever else is switched on.
    /// Optional so older settings decode.
    public var remindersOnly: Bool?
    /// She set quiet hours of her own on the Nudges page. Nil: quiet hours follow her awake
    /// hours (quiet is when she's asleep), read at plan time. Optional so older settings decode.
    public var ownQuietHours: Bool?
    /// "Start your day" and "Close out the day" have their own switches and times, kept apart
    /// from `enabled` so settings saved before they existed turn them on. Optional so older
    /// settings decode; nil start time is the start of the awake hours, nil close time 9 PM.
    /// Since Q18 the switches only say whether each ritual also notifies, and the times come from
    /// Planner (`NudgePreferences.effective`): a saved time here is an older one, carried over once.
    public var startDayOff: Bool?
    public var startDayMinute: Int?
    public var closeOutOff: Bool?
    public var closeOutMinute: Int?
    public var startDayOn: Bool {
        get { startDayOff != true }
        set { startDayOff = newValue ? nil : true }
    }
    public var closeOutOn: Bool {
        get { closeOutOff != true }
        set { closeOutOff = newValue ? nil : true }
    }
    public static let standardCloseOutMinute = 21 * 60
    /// The kinds that actually go out.
    public var activeKinds: Set<NudgeKind> { remindersOnly == true ? enabled.intersection([.reminder]) : enabled }

    public var noticedOffKinds: Set<Noticing.Kind> {
        get { Set((noticedOff ?? []).compactMap(Noticing.Kind.init(rawValue:))) }
        set { noticedOff = newValue.map(\.rawValue).sorted() }
    }

    public init(enabled: Set<NudgeKind> = Set(NudgeKind.allCases), quietStart: Int = 22 * 60, quietEnd: Int = 7 * 60,
                dailyMaximum: Int = 6, reminderLead: Int = 10, pacingMinute: Int = 9 * 60,
                resurfacingMinute: Int = 15 * 60, resurfaceAfterDays: Int = 14) {
        self.enabled = enabled
        self.quietStart = quietStart
        self.quietEnd = quietEnd
        self.dailyMaximum = dailyMaximum
        self.reminderLead = reminderLead
        self.pacingMinute = pacingMinute
        self.resurfacingMinute = resurfacingMinute
        self.resurfaceAfterDays = resurfaceAfterDays
    }

    public static let standard = NudgeSettings()

    /// True when `minute` falls in quiet hours.
    public func isQuiet(_ minute: Int) -> Bool {
        if quietStart == quietEnd { return false }
        if quietStart < quietEnd { return minute >= quietStart && minute < quietEnd }
        return minute >= quietStart || minute < quietEnd
    }
}

/// A timed item that may get a reminder.
public struct TimedItem: Sendable, Equatable {
    public var id: String
    public var title: String
    public var day: LocalDay
    public var startMinute: Int
    public var isEvent: Bool
    public var isDone: Bool

    public init(id: String, title: String, day: LocalDay, startMinute: Int, isEvent: Bool = false, isDone: Bool = false) {
        self.id = id
        self.title = title
        self.day = day
        self.startMinute = startMinute
        self.isEvent = isEvent
        self.isDone = isDone
    }
}

/// A project with a deadline, as the planner needs it.
public struct PacedProject: Sendable, Equatable {
    public var id: String
    public var title: String
    public var startDay: LocalDay
    public var due: LocalDay
    public var done: Int
    public var total: Int
    public var nextStep: String?

    public init(id: String, title: String, startDay: LocalDay, due: LocalDay, done: Int, total: Int, nextStep: String? = nil) {
        self.id = id
        self.title = title
        self.startDay = startDay
        self.due = due
        self.done = done
        self.total = total
        self.nextStep = nextStep
    }

    /// How far behind the straight line from start to deadline the work is, from 0 to 1.
    /// 0 means on pace or ahead.
    public func lag(today: LocalDay) -> Double {
        guard total > 0 else { return 0 }
        let span = max(1, startDay.days(until: due))
        let elapsed = min(max(0, startDay.days(until: today)), span)
        let expected = Double(elapsed) / Double(span)
        let actual = Double(done) / Double(total)
        return max(0, expected - actual)
    }
}

/// An Anytime item that might be brought back up.
public struct ResurfaceCandidate: Sendable, Equatable {
    public var id: String
    public var title: String
    public var lastTouched: LocalDay

    public init(id: String, title: String, lastTouched: LocalDay) {
        self.id = id
        self.title = title
        self.lastTouched = lastTouched
    }
}

/// A day as "Start your day" and "Close out the day" need it.
public struct DayRitual: Sendable, Equatable {
    public var day: LocalDay
    public var started: Bool
    public var closed: Bool
    /// Tasks and events on the day.
    public var things: Int
    /// The first open timed thing.
    public var firstTitle: String?
    public var firstMinute: Int?
    /// Tasks done and in all.
    public var done: Int
    public var total: Int

    public init(day: LocalDay, started: Bool = false, closed: Bool = false, things: Int = 0,
                firstTitle: String? = nil, firstMinute: Int? = nil, done: Int = 0, total: Int = 0) {
        self.day = day
        self.started = started
        self.closed = closed
        self.things = things
        self.firstTitle = firstTitle
        self.firstMinute = firstMinute
        self.done = done
        self.total = total
    }
}

/// One notification to schedule. `id` is stable, so planning again replaces rather than duplicates.
public struct PlannedNudge: Sendable, Equatable, Identifiable {
    public var id: String
    public var kind: NudgeKind
    public var day: LocalDay
    public var minute: Int
    public var title: String
    public var body: String
    /// The entry or project the nudge is about. Done, Later and Tomorrow act on it.
    public var subjectID: String
    /// Reminders on tasks offer Done, Later and Tomorrow; events and other kinds offer none.
    public var offersActions: Bool
}

/// Decides which nudges to schedule. Pure: the app feeds it the day and hands the result
/// to UserNotifications. It runs on app open, after each change, and in background refresh.
public enum NudgePlanner {
    /// How far ahead reminders are planned. iOS keeps at most 64 pending notifications.
    public static let horizonDays = 2
    public static let pendingLimit = 60
    /// A project counts as behind once it trails its pace by this much.
    public static let behindThreshold = 0.15

    public static func plan(today: LocalDay, minuteNow: Int, settings: NudgeSettings,
                            timed: [TimedItem], projects: [PacedProject], anytime: [ResurfaceCandidate],
                            noticed: Noticing? = nil, alreadyShownToday: Int = 0,
                            rituals: [DayRitual] = [], name: String? = nil, awakeStart: Int = 7 * 60,
                            startRitual: Bool = true, closeRitual: Bool = true) -> [PlannedNudge] {
        var out: [PlannedNudge] = []

        func isFuture(_ day: LocalDay, _ minute: Int) -> Bool {
            day > today || (day == today && minute > minuteNow)
        }

        // Reminders: a lead before each open timed item. One that falls in quiet hours is dropped,
        // because moving it to the end of quiet hours would land after the item has started.
        if settings.activeKinds.contains(.reminder) {
            for item in timed where !item.isDone {
                guard today.days(until: item.day) < horizonDays else { continue }
                var day = item.day
                var minute = item.startMinute - settings.reminderLead
                if minute < 0 { minute += 24 * 60; day = day.adding(days: -1) }
                guard isFuture(day, minute), !settings.isQuiet(minute) else { continue }
                out.append(PlannedNudge(
                    id: "reminder.\(item.id).\(item.day.iso)", kind: .reminder, day: day, minute: minute,
                    title: item.title,
                    body: settings.reminderLead == 0 ? "Now" : "At \(Labels.time(minute: item.startMinute))",
                    subjectID: item.id, offersActions: !item.isEvent))
            }
        }

        // Pacing: one nudge for the project furthest behind, at the pacing time.
        if settings.activeKinds.contains(.pacing) {
            let behind = projects
                .filter { $0.due >= today && $0.done < $0.total && $0.lag(today: today) >= behindThreshold }
                .sorted { $0.lag(today: today) > $1.lag(today: today) }
            if let p = behind.first, let (day, minute) = slot(settings.pacingMinute, today: today, now: minuteNow, settings: settings) {
                let due = DeadlinePace.label(due: p.due, today: today)
                let body = p.nextStep.map { "Due \(due). Next: \($0)" } ?? "Due \(due)."
                out.append(PlannedNudge(id: "pacing.\(p.id).\(day.iso)", kind: .pacing, day: day, minute: minute,
                                        title: p.title, body: body, subjectID: p.id, offersActions: false))
            }
        }

        // Resurfacing: the longest-waiting Anytime item, once a day.
        if settings.activeKinds.contains(.resurfacing) {
            let stale = anytime
                .filter { $0.lastTouched.days(until: today) >= settings.resurfaceAfterDays }
                .sorted { $0.lastTouched < $1.lastTouched }
            if let item = stale.first, let (day, minute) = slot(settings.resurfacingMinute, today: today, now: minuteNow, settings: settings) {
                let waited = item.lastTouched.days(until: today)
                out.append(PlannedNudge(id: "resurface.\(item.id).\(day.iso)", kind: .resurfacing, day: day, minute: minute,
                                        title: item.title, body: "Waiting in Anytime for \(waited / 7) weeks. Still want it?",
                                        subjectID: item.id, offersActions: true))
            }
        }

        // Mira noticed: today only (tomorrow's line isn't known yet), never in quiet hours.
        if settings.activeKinds.contains(.noticed), let n = noticed {
            let minute = settings.noticedMinute ?? (12 * 60 + 30)
            if minute > minuteNow, !settings.isQuiet(minute) {
                out.append(PlannedNudge(id: "noticed.\(today.iso)", kind: .noticed, day: today, minute: minute,
                                        title: "Mira noticed", body: n.text, subjectID: n.kind.rawValue, offersActions: false))
            }
        }

        // The daily maximum: reminders win, then pacing, then resurfacing, then noticed; earlier wins within a kind.
        let priority: [NudgeKind: Int] = [.reminder: 0, .pacing: 1, .resurfacing: 2, .noticed: 3]
        out.sort { a, b in
            if a.day != b.day { return a.day < b.day }
            if priority[a.kind]! != priority[b.kind]! { return priority[a.kind]! < priority[b.kind]! }
            return a.minute < b.minute
        }
        var used: [LocalDay: Int] = [today: alreadyShownToday]
        var kept: [PlannedNudge] = []
        for n in out {
            let count = used[n.day, default: 0]
            guard count < settings.dailyMaximum else { continue }
            used[n.day] = count + 1
            kept.append(n)
        }
        // Start your day and Close out the day: outside the daily maximum, never in quiet hours
        // (skipped there, not moved), and not when Proactivity is Quiet.
        if settings.remindersOnly != true {
            for r in rituals where today.days(until: r.day) >= 0 && today.days(until: r.day) < horizonDays && !r.closed {
                let startAt = settings.startDayMinute ?? awakeStart
                if startRitual, settings.startDayOn, !r.started, isFuture(r.day, startAt), !settings.isQuiet(startAt) {
                    kept.append(PlannedNudge(id: "startday.\(r.day.iso)", kind: .startDay, day: r.day, minute: startAt,
                                             title: startTitle(name), body: startBody(r), subjectID: r.day.iso, offersActions: false))
                }
                let closeAt = settings.closeOutMinute ?? NudgeSettings.standardCloseOutMinute
                if closeRitual, settings.closeOutOn, isFuture(r.day, closeAt), !settings.isQuiet(closeAt) {
                    let open = max(0, r.total - r.done)
                    kept.append(PlannedNudge(id: "closeout.\(r.day.iso)", kind: .closeOut, day: r.day, minute: closeAt,
                                             title: "Close out the day", body: closeBody(r), subjectID: r.day.iso,
                                             offersActions: open > 0))
                }
            }
        }
        kept.sort { ($0.day, $0.minute) < ($1.day, $1.minute) }
        return Array(kept.prefix(pendingLimit))
    }

    static func startTitle(_ name: String?) -> String {
        let n = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? "Good morning" : "Good morning, \(n)"
    }

    static func startBody(_ r: DayRitual) -> String {
        let ask = "What's your one line for today?"
        guard r.things > 0 else { return "Nothing planned yet. \(ask)" }
        var body = "\(r.things) \(r.things == 1 ? "thing" : "things") today."
        if let title = r.firstTitle, let m = r.firstMinute { body += " First up: \(title) at \(Labels.time(minute: m))." }
        return body + " " + ask
    }

    static func closeBody(_ r: DayRitual) -> String {
        let open = max(0, r.total - r.done)
        if r.total == 0 { return "A minute to look back on today." }
        if open == 0 { return "All done. Nice." }
        return "\(r.done) of \(r.total) done. \(open) still open can move to tomorrow."
    }

    /// Today at `minute` if that is still ahead and not quiet, otherwise tomorrow; moved to the
    /// end of quiet hours when it falls inside them.
    static func slot(_ minute: Int, today: LocalDay, now: Int, settings: NudgeSettings) -> (LocalDay, Int)? {
        var m = minute
        if settings.isQuiet(m) { m = settings.quietEnd }
        if m > now { return (today, m) }
        return (today.adding(days: 1), m)
    }
}

/// When Mira asks to send notifications, and the one line that says why (build 14, 5.11: iOS's
/// question appeared the moment Today first opened, with no reason given). Mira asks only once
/// she has something it would nudge her about, after saying what she'd get, and only when she
/// taps Allow; "Not now" stops the line on this device.
public enum NudgeAsk {
    /// Whether Today shows the line: iOS hasn't asked yet, she hasn't said not now, and there is
    /// a nudge waiting to be sent.
    public static func shows(notAsked: Bool, dismissed: Bool, planned: [PlannedNudge]) -> Bool {
        notAsked && !dismissed && !planned.isEmpty
    }

    /// The line: a reminder names its thing, anything else says what nudges are for.
    public static func line(_ planned: [PlannedNudge]) -> String {
        if let r = planned.first(where: { $0.kind == .reminder }) {
            return "Want a nudge before “\(r.title)”? Mira can remind you of timed things."
        }
        return "Mira can nudge you before timed things and when a project falls behind."
    }

    public static let allow = "Allow nudges"
    public static let notNow = "Not now"
}
