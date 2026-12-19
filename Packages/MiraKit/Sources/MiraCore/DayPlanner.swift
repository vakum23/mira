import Foundation

/// Plan my day (Design/feedback/smarter-mira.md): compares the day's open tasks with the free
/// time between events, inside awake hours, and with how many she usually finishes. Only when
/// the day is too full does it offer a plan: the top three to keep, and what could move to the
/// lighter days later in the week. It moves nothing; the plan is shown and she says yes.
public enum DayPlanner {
    public struct Task: Equatable, Sendable {
        public var id: UUID
        public var title: String
        /// Higher keeps it today: timed, carried over, in a project, older.
        public var weight: Int
        /// A task with a time is kept where it is; only loose tasks move.
        public var movable: Bool

        public init(id: UUID, title: String, weight: Int, movable: Bool = true) {
            self.id = id
            self.title = title
            self.weight = weight
            self.movable = movable
        }
    }

    public struct Move: Equatable, Sendable {
        public var id: UUID
        public var title: String
        public var to: LocalDay
    }

    public struct Plan: Equatable, Sendable {
        /// Open tasks today, and about how many fit.
        public var open: Int
        public var room: Int
        /// The three to do first.
        public var keep: [Task]
        /// What could go to a lighter day this week.
        public var moves: [Move]
    }

    /// Free minutes left today: awake time from `now` on, less what's booked.
    public static func freeMinutes(busy: [Range<Int>], awake: AwakeHours, from now: Int) -> Int {
        var free = 0
        for span in awake.awakeSpans {
            let start = max(span.lowerBound, now)
            guard start < span.upperBound else { continue }
            var minutes = Array(repeating: true, count: span.upperBound - start)
            for b in busy {
                let lo = max(b.lowerBound, start), hi = min(b.upperBound, span.upperBound)
                if lo < hi { for m in lo..<hi { minutes[m - start] = false } }
            }
            free += minutes.filter { $0 }.count
        }
        return free
    }

    /// About how many tasks fit: what she usually finishes in a day (one more than that, so a
    /// good day isn't called full, and never under three, so a new start with no history isn't
    /// either), and no more than one per half hour free.
    public static func room(freeMinutes: Int, usualPerDay: Double) -> Int {
        let byHabit = max(3, Int(usualPerDay.rounded(.up)) + 1)
        let byTime = freeMinutes / 30
        return max(1, min(byHabit, byTime))
    }

    /// A plan when the day is too full, else nil. `later` are the days it may move things to,
    /// each with how many tasks it already holds; the lightest day takes the next move.
    public static func plan(tasks: [Task], freeMinutes: Int, usualPerDay: Double,
                            later: [(day: LocalDay, load: Int)]) -> Plan? {
        let room = room(freeMinutes: freeMinutes, usualPerDay: usualPerDay)
        guard tasks.count > room else { return nil }
        let ranked = tasks.sorted { $0.weight != $1.weight ? $0.weight > $1.weight : $0.title < $1.title }
        let keep = Array(ranked.prefix(3))
        // Keep up to the room; the lowest-ranked movable ones beyond it could move.
        let staying = Set(ranked.prefix(max(room, keep.count)).map(\.id))
        let candidates = ranked.reversed().filter { $0.movable && !staying.contains($0.id) }
        var loads = later
        // Nothing that could move (all timed or repeating), or nowhere to move it: no plan.
        guard !loads.isEmpty, !candidates.isEmpty else { return nil }
        var moves: [Move] = []
        for t in candidates.reversed() {
            let i = loads.indices.min { loads[$0].load != loads[$1].load ? loads[$0].load < loads[$1].load : loads[$0].day < loads[$1].day }!
            moves.append(Move(id: t.id, title: t.title, to: loads[i].day))
            loads[i].load += 1
        }
        return Plan(open: tasks.count, room: room, keep: keep, moves: moves)
    }
}
