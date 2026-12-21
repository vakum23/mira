import Foundation

/// The days Move to offers as one tap from the week's tray: the week on screen from today on,
/// or the next seven days when that week is over (UX review W9).
public enum TrayDays {
    public static func quick(week: [LocalDay], today: LocalDay) -> [LocalDay] {
        let ahead = week.filter { $0 >= today }
        return ahead.isEmpty ? (0..<7).map { today.adding(days: $0) } : ahead
    }
}
