import Foundation

extension Labels {
    /// What she said, as a span: "3 – 4 PM", "11 AM – 1 PM", "10 PM – 2 AM", or "3 PM" with no
    /// length. Quick Add's chips and the Parse review show the whole range, not just the start.
    public static func timeSpan(start: Int, length: Int?) -> String {
        guard let length, length > 0 else { return time(minute: start) }
        let end = (start + length) % (24 * 60)
        let samePeriod = (start % (24 * 60) < 12 * 60) == (end < 12 * 60) && length < 12 * 60
        // "3 – 4 PM": a whole hour is said without ":00", as with its period.
        let bare = time(minute: start, withPeriod: false)
        let first = samePeriod ? (bare.hasSuffix(":00") ? String(bare.dropLast(3)) : bare) : time(minute: start)
        return "\(first) – \(time(minute: end))"
    }
}
