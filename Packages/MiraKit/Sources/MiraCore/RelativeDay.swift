import Foundation

/// The one way a day reads from today, on every screen (UI recheck R8): "today", "tomorrow",
/// "in 4 days", "in 3 weeks", "in a month", "yesterday", "5 days ago", "2 weeks ago".
public enum RelativeDay {
    public static func words(_ day: LocalDay, today: LocalDay) -> String { words(days: today.days(until: day)) }

    public static func words(days n: Int) -> String {
        switch n {
        case 0: return "today"
        case 1: return "tomorrow"
        case -1: return "yesterday"
        case 2..<14: return "in \(n) days"
        case 14..<60: return "in \(n / 7) weeks"
        case 60...:
            let m = Int((Double(n) / 30.4).rounded())
            return m == 1 ? "in a month" : "in \(m) months"
        case -13 ... -2: return "\(-n) days ago"
        default: return "\(Int((Double(-n) / 7).rounded())) weeks ago"
        }
    }
}
