import Foundation

/// A length set by its end time: an end at or before the start runs past midnight (UX review W15).
public enum EndTime {
    public static func end(start: Int, minutes: Int) -> Int { (start + minutes) % 1440 }

    public static func minutes(start: Int, end: Int) -> Int {
        let m = (end - start + 1440) % 1440
        return m == 0 ? 1440 : max(5, m)
    }
}
