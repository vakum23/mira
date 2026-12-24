import Foundation

/// The names for things with no time, one each everywhere (build 14, 5.38: a day's untimed things
/// were "Any time", "No time" and "Anytime").
public enum TimeWords {
    /// A day's things with no time: the heading, the picker's choice, the week's row.
    public static let noSetTime = "No set time"
    /// Only for things with no day at all.
    public static let anytime = "Anytime"
}
