import Foundation

extension NebulaGroup {
    /// How many of the review's groups go in its first column, so the two columns come out as even
    /// as they can (Q23). Events takes two rows when past events have their own switch under it.
    public static func firstColumn(_ groups: [NebulaGroup], pastEvents: Bool) -> Int {
        ImportColumns.first(groups.map { $0 == .events && pastEvents ? 2 : 1 })
    }
}

/// The review's two columns on a wide screen, for any import.
public enum ImportColumns {
    /// How many of the groups go in the first column, given how many rows each takes.
    public static func first(_ rows: [Int]) -> Int {
        let all = rows.reduce(0, +)
        func gap(_ n: Int) -> Int { abs(all - 2 * rows.prefix(n).reduce(0, +)) }
        // On a tie the first column is the longer one.
        return (0...rows.count).min { (gap($0), -$0) < (gap($1), -$1) } ?? 0
    }
}
