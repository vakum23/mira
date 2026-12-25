import Foundation

/// What a line on a calendar day is.
public enum DayRowKind: Sendable, Equatable { case event, task, loop, routine }

/// A line on a calendar day, as far as deciding where it goes.
public protocol DayRow {
    var rowKind: DayRowKind { get }
    /// Minutes after midnight, or nil when it has no time.
    var start: Int? { get }
    var done: Bool { get }
    /// A long block such as "work, 9 to 5": a line of its own, not a row.
    var isBand: Bool { get }
}

/// How a day is summed up in Calendar, so a day with 35 tasks reads as well as one with three
/// (astrid, Dec 21: "all my tasks, like, smushed in my calendar view"). Worked out from the day's
/// lines each time it is drawn, never kept.
public struct DaySummary<Row: DayRow> {
    /// Work and other long blocks.
    public let bands: [Row]
    /// Events with no time.
    public let allDay: [Row]
    /// Everything with a time, in time order, ticked or not.
    public let timed: [Row]
    /// Open tasks with no time.
    public let anyTime: [Row]
    /// Ticked tasks with no time.
    public let ticked: [Row]

    /// Up to this many open tasks with no time show without a fold.
    public static var smallDay: Int { 5 }
    /// How many open tasks a day card shows before "+12 more".
    public static var cardTasks: Int { 3 }

    public init(_ lines: [Row]) {
        bands = lines.filter(\.isBand)
        let rows = lines.filter { !$0.isBand }
        allDay = rows.filter { $0.start == nil && $0.rowKind == .event }
        timed = rows.filter { $0.start != nil }.enumerated()
            .sorted { ($0.element.start ?? 0, $0.offset) < ($1.element.start ?? 0, $1.offset) }.map(\.element)
        let loose = rows.filter { $0.start == nil && $0.rowKind != .event }
        anyTime = loose.filter { !$0.done }
        ticked = loose.filter(\.done)
    }

    private static func isTask(_ r: Row) -> Bool { r.rowKind == .task || r.rowKind == .loop }

    /// Events with a time, as Today's header counts them.
    public var events: Int { timed.filter { $0.rowKind == .event }.count }
    /// Tasks with a time, a task of 4 hours or more (drawn as a band) among them. Before Dec 21
    /// a long task fell out of "to do" while Close out's "N of M" still counted it.
    private var timedTasks: [Row] { (timed + bands).filter(Self.isTask) }
    /// Tasks still open, with a time or not.
    public var toDo: Int { timedTasks.filter { !$0.done }.count + anyTime.count }
    /// Tasks ticked, with a time or not.
    public var done: Int { timedTasks.filter(\.done).count + ticked.count }

    /// "15 to do", or "20 done" once nothing is left; nil on a day with no tasks.
    public var tasksLine: String? { toDo > 0 ? "\(toDo) to do" : done > 0 ? "\(done) done" : nil }
    /// "6 events · 15 to do".
    public var headline: String {
        [events > 0 ? "\(events) event\(events == 1 ? "" : "s")" : nil, tasksLine].compactMap { $0 }.joined(separator: " · ")
    }

    /// What an hour page holds, for its own header: "1 event · 1 to do". Today's Schedule shows
    /// only things with a time; the tasks without one have their own list and count, so the two
    /// headers never give one day two different task counts (UX review P1).
    public var scheduleLine: String {
        let open = timedTasks.filter { !$0.done }.count
        let ticked = timedTasks.filter(\.done).count
        // "to do" is the whole day's count everywhere (Calendar's Day, Plan my day); the hours
        // count only what has a time, and say so (UX recheck P1, UI recheck R11).
        let tasks = open > 0 ? "\(open) at a set time" : ticked > 0 ? "\(ticked) done" : nil
        return [events > 0 ? "\(events) event\(events == 1 ? "" : "s")" : nil, tasks].compactMap { $0 }.joined(separator: " · ")
    }

    /// The Any time tasks need a fold.
    public var foldsAnyTime: Bool { anyTime.count > Self.smallDay }
    public var isEmpty: Bool { allDay.isEmpty && timed.isEmpty && anyTime.isEmpty && ticked.isEmpty }

    /// A day card's rows: events and timed things, then a few open tasks. Ticked tasks take no row.
    public struct Card {
        public let timed: [Row]
        public let tasks: [Row]
        /// Open tasks not shown: "+12 more".
        public let more: Int
        /// "20 done".
        public let done: Int
        public var isEmpty: Bool { timed.isEmpty && tasks.isEmpty && done == 0 }
    }

    /// - Parameter tasks: how many open tasks with no time to show; nil shows them all.
    public func card(tasks limit: Int? = DaySummary.cardTasks) -> Card {
        let shown = limit.map { Array(anyTime.prefix($0)) } ?? anyTime
        return Card(timed: allDay + timed.filter { !($0.done && Self.isTask($0)) }, tasks: shown,
                    more: anyTime.count - shown.count, done: done)
    }
}

/// What fits in a month cell: bars first, then deadlines, then events, and "+4" for the rest.
public struct MonthCellFill: Equatable, Sendable {
    public let due: Int
    public let events: Int
    public let more: Int

    /// - Parameters:
    ///   - barRows: lines taken by the bars drawn in the cell.
    ///   - hiddenBars: bars on this day with no line of their own.
    public init(barRows: Int, hiddenBars: Int = 0, due: Int, events: Int, room: Int = 3) {
        let d = min(due, max(0, room - barRows))
        let e = min(events, max(0, room - barRows - d))
        self.due = d
        self.events = e
        more = hiddenBars + (due - d) + (events - e)
        spare = more > 0 ? 0 : max(0, room - barRows - d - e)
    }

    /// Lines no item takes. A name may wrap onto one of them (build 14 review: "Quarterly plan…"
    /// cut in a cell with room under it).
    public let spare: Int

    /// Lines the name at `index` may take, counting deadlines first, then events: the first
    /// `spare` names get a second line.
    public func lines(at index: Int) -> Int { index < spare ? 2 : 1 }
}

/// Which line each bar takes, so two that overlap never share one and one that spans days keeps
/// its line all the way across.
public enum BarLanes {
    /// Lanes in the order the bars came in.
    public static func pack(_ bars: [ClosedRange<LocalDay>]) -> [Int] {
        var out = Array(repeating: 0, count: bars.count)
        var ends: [LocalDay] = []
        let order = bars.indices.sorted {
            (bars[$0].lowerBound, bars[$1].upperBound, $0) < (bars[$1].lowerBound, bars[$0].upperBound, $1)
        }
        for i in order {
            if let l = ends.firstIndex(where: { $0 < bars[i].lowerBound }) {
                out[i] = l
                ends[l] = bars[i].upperBound
            } else {
                out[i] = ends.count
                ends.append(bars[i].upperBound)
            }
        }
        return out
    }
}

/// Side by side places for things at the same time in one column of the week.
public enum TimeLanes {
    public struct Place: Equatable, Sendable {
        /// nil when the column has no room for it.
        public let lane: Int?
        /// How many share the width.
        public let of: Int
        /// Things at the same time that had no room, said on the last block: "+2".
        public let more: Int
    }

    /// - Parameter max: how many the column can hold side by side and still be read.
    public static func place(_ spans: [Range<Int>], max most: Int) -> [Place] {
        let most = Swift.max(1, most)
        var ends: [Int] = []
        var lane = Array(repeating: 0, count: spans.count)
        // Things that touch one another, directly or through a neighbour, share one set of
        // columns, so no two of them are drawn over each other.
        var group = Array(repeating: 0, count: spans.count)
        var reach = Int.min, g = -1
        for i in spans.indices.sorted(by: { (spans[$0].lowerBound, $0) < (spans[$1].lowerBound, $1) }) {
            if spans[i].lowerBound >= reach { g += 1; ends = [] }
            reach = Swift.max(reach, spans[i].upperBound)
            group[i] = g
            let l = ends.firstIndex { $0 <= spans[i].lowerBound } ?? ends.count
            if l == ends.count { ends.append(0) }
            ends[l] = spans[i].upperBound
            lane[i] = l
        }
        return spans.indices.map { i in
            guard lane[i] < most else { return Place(lane: nil, of: most, more: 0) }
            let of = spans.indices.filter { group[$0] == group[i] }.map { lane[$0] + 1 }.max() ?? 1
            let hidden = lane[i] == most - 1
                ? spans.indices.filter { lane[$0] >= most && spans[i].contains(spans[$0].lowerBound) }.count : 0
            return Place(lane: lane[i], of: min(most, Swift.max(of, lane[i] + 1)), more: hidden)
        }
    }
}

/// Where Today's hour page starts.
public enum ScheduleStart {
    /// The current hour, when nothing with a time comes before now (or the hour of what comes
    /// first, if sooner); nil when something does, and the page starts where it always has.
    /// At least two hours always show.
    public static func hour(now: Int, starts: [Int], from: Int, to: Int) -> Int? {
        guard !starts.contains(where: { $0 < now }) else { return nil }
        return max(from, min(now / 60, to - 2))
    }

    /// The hour today's page opens at: the start of whatever is still going on (or now, when
    /// nothing is), so the page opens near now; what ended before it folds away. At least two
    /// hours always show.
    public static func hour(now: Int, spans: [Range<Int>], from: Int, to: Int) -> Int {
        let going = spans.filter { $0.lowerBound <= now && $0.upperBound > now }.map(\.lowerBound).min() ?? now
        return max(from, min(min(going, now) / 60, to - 2))
    }
}
