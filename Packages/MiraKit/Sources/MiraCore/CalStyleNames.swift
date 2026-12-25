import Foundation

/// One set of view names, in one order, for Day and Week (UX review P12): "Agenda" is a list by
/// time, "Blocks" the hours, "Pages" what you wrote; then Habits, and the view each scale has of
/// its own (To do on a day, Projects in a week). Saved choices keep their old ids.
public enum CalStyleNames {
    public static func label(_ id: String) -> String {
        switch id {
        case "List": return "Agenda"
        // The hours view is "Schedule" in its switch, as its card and Today call it (5.49).
        case "Blocks": return "Schedule"
        case "Journal", "Spread": return "Pages"
        default: return id
        }
    }

    /// Where a view sits in the shared order.
    public static func rank(_ id: String) -> Int {
        ["Agenda", "Schedule", "Pages", "Habits", "To do", "Projects"].firstIndex(of: label(id)) ?? 99
    }

    public static func ordered(_ ids: [String]) -> [String] {
        ids.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }
}
