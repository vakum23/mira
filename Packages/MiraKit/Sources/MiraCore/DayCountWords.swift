import Foundation

/// Today's task counts told one way everywhere (UX recheck P1, UI recheck R11): "to do" is the
/// whole day's open tasks (Calendar's Day and Plan my day say "37 to do"), the Today list says
/// "36 on your list", the Schedule "1 at a set time", and Plan my day shows how they add up.
public enum DayCountWords {
    /// The Today list's header: "36 on your list", "34 on your list · 2 done", "36 done".
    public static func list(total: Int, done: Int) -> String {
        let open = max(0, total - done)
        if open == 0 { return done > 0 ? "\(done) done" : "" }
        return done > 0 ? "\(open) on your list · \(done) done" : "\(open) on your list"
    }

    /// Plan my day's line: "37 to do today: 36 on your list, 1 at a set time".
    public static func plan(open: Int, timed: Int) -> String {
        let listed = max(0, open - timed)
        guard timed > 0, listed > 0 else { return "\(open) to do today" }
        return "\(open) to do today: \(listed) on your list, \(timed) at a set time"
    }
}
