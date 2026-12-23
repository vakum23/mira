import Foundation

/// What the event form edits (New event and Edit event), whether the event is in a device calendar
/// or kept in Mira. Its days and times change only through the methods here, so the start and end
/// always make sense: moving the start keeps the length, the end is never before the start, and
/// 11 PM to 1 AM runs into the next day.
public struct EventDraft: Equatable, Sendable {
    public var title: String
    public private(set) var isAllDay: Bool
    public private(set) var startDay: LocalDay
    /// Minutes after midnight. Kept while the event is all day, so switching back restores them.
    public private(set) var startMinute: Int
    /// The last day, inclusive.
    public private(set) var endDay: LocalDay
    public private(set) var endMinute: Int
    public var calendarID: String?
    public var location: String
    public var notes: String
    public var repeatRule: RepeatRule?
    /// Minutes before the start (before midnight for an all-day event); nil is no alert.
    public var alert: Int?

    static let day = 24 * 60

    public init(title: String = "", startDay: LocalDay, startMinute: Int = 9 * 60, minutes: Int = 60, calendarID: String? = nil,
                location: String = "", notes: String = "", repeatRule: RepeatRule? = nil, alert: Int? = nil) {
        self.title = title
        self.isAllDay = false
        self.startDay = startDay
        self.startMinute = startMinute
        self.endDay = startDay
        self.endMinute = startMinute
        self.calendarID = calendarID
        self.location = location
        self.notes = notes
        self.repeatRule = repeatRule
        self.alert = alert
        setLength(max(0, minutes))
    }

    /// An all-day event, from its first day through its last.
    public init(title: String = "", allDay first: LocalDay, through last: LocalDay, calendarID: String? = nil,
                location: String = "", notes: String = "", repeatRule: RepeatRule? = nil, alert: Int? = nil) {
        self.init(title: title, startDay: first, calendarID: calendarID, location: location, notes: notes,
                  repeatRule: repeatRule, alert: alert)
        isAllDay = true
        endDay = max(first, last)
    }

    /// Where a new event starts, everywhere (build 13: three answers before, the next free half
    /// hour, 12 PM and 9 AM): today, the next free half hour after now; another day, the first
    /// free half hour from when her day starts.
    public static func defaultStart(on day: LocalDay, today: LocalDay, now: Int, dayStart: Int, busy: [Range<Int>]) -> Int {
        nextFreeHalfHour(now: day == today ? now : max(0, dayStart - 1), busy: busy)
    }

    /// Today's + (build 10): the first half hour after `now` that nothing timed covers. `busy` is
    /// each timed thing's minutes, start up to its end. Late in a full day, the day's last half hour.
    public static func nextFreeHalfHour(now: Int, busy: [Range<Int>]) -> Int {
        let last = Self.day - 30
        var m = (max(0, now) / 30 + 1) * 30
        while m < last {
            if !busy.contains(where: { $0.overlaps(m..<(m + 30)) }) { return m }
            m += 30
        }
        return last
    }

    /// A new event on `day`: at the slot she held, else the next full hour today or 9 AM on another
    /// day, for an hour.
    public static func new(on day: LocalDay, at minute: Int? = nil, today: LocalDay, now: Int) -> EventDraft {
        let start = minute ?? (day == today ? min((now / 60 + 1) * 60, 23 * 60) : 9 * 60)
        return EventDraft(startDay: day, startMinute: max(0, min(Self.day - 5, start)))
    }

    /// The trimmed title, or nil when there is none.
    public var validTitle: String? {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    /// From the start to the end, in minutes. For an all-day event, the time it had.
    public var minutes: Int { startDay.days(until: endDay) * Self.day + endMinute - startMinute }

    /// The end is on a later day than the start.
    public var endsLater: Bool { endDay > startDay }

    private mutating func setLength(_ minutes: Int) {
        let end = startMinute + minutes
        endDay = startDay.adding(days: end / Self.day)
        endMinute = end % Self.day
    }

    // MARK: Her changes

    /// Moves the start to another day; the end moves with it, and so does "every Thursday" when
    /// the day it named is the day the event was on.
    public mutating func setStart(day new: LocalDay) {
        let span = startDay.days(until: endDay)
        if let days = repeatRule?.days, days == [startDay.weekday] { repeatRule?.days = [new.weekday] }
        startDay = new
        endDay = new.adding(days: span)
    }

    /// Moves the start to another time; the event stays as long as it was.
    public mutating func setStart(minute new: Int) {
        let length = minutes
        startMinute = new
        setLength(length)
    }

    /// The last day: never before the first. An end that would land at or before the start goes
    /// an hour after it.
    public mutating func setEnd(day new: LocalDay) {
        endDay = max(new, startDay)
        if !isAllDay && minutes <= 0 { setLength(60) }
    }

    /// The end time. On an event shorter than a day it is the first such time after the start, so
    /// 1 AM on an 11 PM event is the next morning.
    public mutating func setEnd(minute new: Int) {
        let short = minutes < Self.day
        endMinute = new
        if short { endDay = new < startMinute ? startDay.adding(days: 1) : startDay }
    }

    /// She picked another repeat, rather than it following the start to a new day.
    public func choseRepeat(from old: EventDraft) -> Bool {
        var moved = old
        moved.setStart(day: startDay)
        return repeatRule != old.repeatRule && repeatRule != moved.repeatRule
    }

    public mutating func setAllDay(_ on: Bool) {
        guard on != isAllDay else { return }
        if on {
            if minutes < Self.day { endDay = startDay } else if endMinute == 0 { endDay = endDay.adding(days: -1) }
            // "15 minutes before" means nothing without a time: 9 AM on the day, or on the day before.
            alert = alert.map { max(0, $0 / Self.day) * Self.day - 9 * 60 }
        } else {
            if endDay == startDay {
                if endMinute < startMinute { endDay = startDay.adding(days: 1) } else if endMinute == startMinute { setLength(60) }
            }
            alert = alert.map { max(0, $0 + 9 * 60) }
        }
        isAllDay = on
    }
}

/// The alerts the form offers, in plain words.
public enum EventAlert {
    public static func choices(allDay: Bool, including current: Int?) -> [(minutes: Int, label: String)] {
        var all = allDay ? [-540, 900, 2 * 1440 - 540, 7 * 1440 - 540] : [0, 5, 10, 15, 30, 60, 120, 1440, 2 * 1440, 7 * 1440]
        // One set elsewhere ("45 minutes before") keeps its place in the list.
        if let current, !all.contains(current) { all.append(current); all.sort() }
        return all.map { ($0, label($0, allDay: allDay)) }
    }

    static func label(_ minutes: Int, allDay: Bool) -> String {
        if allDay {
            let days = Int((Double(minutes) / 1440).rounded(.up))
            let time = Labels.time(minute: days * 1440 - minutes)
            if days <= 0 { return "On the day at \(Labels.time(minute: -minutes))" }
            return (days == 1 ? "The day before" : days == 7 ? "A week before" : "\(days) days before") + " at \(time)"
        }
        func n(_ value: Int, _ unit: String) -> String { "\(value) \(unit)\(value == 1 ? "" : "s") before" }
        if minutes == 0 { return "When it starts" }
        if minutes < 0 { return "\(-minutes) minutes after it starts" }
        if minutes % (7 * 1440) == 0 { return n(minutes / (7 * 1440), "week") }
        if minutes % 1440 == 0 { return n(minutes / 1440, "day") }
        if minutes % 60 == 0 { return n(minutes / 60, "hour") }
        return n(minutes, "minute")
    }
}
