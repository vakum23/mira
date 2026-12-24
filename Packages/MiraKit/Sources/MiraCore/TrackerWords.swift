import Foundation

/// The words tracker tiles and toasts use when a number is added.
public enum TrackerWords {
    /// A step as its button says it: "+1", "+2.5".
    public static func step(_ v: Double) -> String { "+" + Labels.number(v) }

    /// The toast after adding to a number: what was added and where it stands now.
    /// "+2 · 14 of 20 km", "+1 · 3 glasses today", "+5 · 140 in all".
    public static func added(_ amount: Double, unit: String?, total: Double, goal: Double?, daily: Bool) -> String {
        let u = (unit ?? "").trimmingCharacters(in: .whitespaces)
        let tail = u.isEmpty ? "" : " \(u)"
        let now = goal.map { "\(Labels.number(total)) of \(Labels.number($0))\(tail)" } ?? "\(Labels.number(total))\(tail)"
        let when = daily ? " today" : (goal == nil ? " in all" : "")
        return "\(step(amount)) · \(now)\(when)"
    }
}

extension TileStyle {
    /// What each tile looks like, said under the chips so the choice is clear.
    public func about(for mode: TrackerMode) -> String {
        switch self {
        case .widget: mode == .thing ? "The cover, how far you are, and buttons to log it." : "The number, its goal bar and a button to add."
        case .ring: "A ring that fills toward the goal."
        case .number: "Just the number. Tap it to add."
        }
    }
}

/// How the welcome sorts what it found: by where each thing was really filed, so the list
/// never promises "this week" for something filed for any time.
public enum WelcomeGroup: String, CaseIterable, Sendable {
    case today = "Today", week = "This week", later = "Later", anytime = "Anytime"

    /// `span` is what the line's words name ("this week"), which wins over the day it was
    /// filed on, so the list says what she wrote.
    public static func of(_ day: LocalDay?, today: LocalDay, span: WelcomeGroup? = nil) -> WelcomeGroup {
        if let span, let day, today.days(until: day) < 7 { return span }
        // "…this week" files with no day (build 14, 5.8) and waits in Anytime under This week.
        if span == .week, day == nil { return .week }
        guard let day else { return .anytime }
        let gap = today.days(until: day)
        if gap <= 0 { return .today }
        return gap < 7 ? .week : .later
    }
}
