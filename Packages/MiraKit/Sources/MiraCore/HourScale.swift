import Foundation

/// The hour page's ruler: minutes to points, with long empty stretches folded into one short
/// "Free until 9 PM" band, so a day with nothing until evening isn't a screen of blank hours
/// (astrid's planner, Dec 21).
public struct HourScale: Equatable, Sendable {
    public let first: Int
    public let last: Int
    public let hourHeight: Double
    public let bandHeight: Double
    /// Folded hours: `a..<b` hides the hours from a to b behind one band.
    public let folds: [Range<Int>]
    /// Points a minute needs down to the next thing written, or to the next hour's line
    /// (build 14, 4.1: every line on Today's schedule is at least 44 tall). An hour holding
    /// more than its height allows stretches; the hour lines stay true, so nothing is pushed
    /// past the next hour's label.
    public let room: [Int: Double]
    /// Knots of the ruler (minute, point) where an hour is stretched; empty when none is.
    private let knotMinutes: [Double]
    private let knotPoints: [Double]

    /// - Parameters:
    ///   - busy: minutes taken by something on the page.
    ///   - marks: minutes that must stay on the page (now, a note).
    ///   - least: the fewest empty hours worth folding.
    public init(first: Int, last: Int, hourHeight: Double, bandHeight: Double = 44,
                busy: [Range<Int>] = [], marks: [Int] = [], least: Int = 3, room: [Int: Double] = [:]) {
        self.first = first
        self.last = last
        self.hourHeight = hourHeight
        self.bandHeight = bandHeight
        self.room = room
        guard last > first else { folds = []; knotMinutes = []; knotPoints = []; return }
        let empty = (first..<last).map { h in
            let hour = h * 60..<(h + 1) * 60
            return !busy.contains { $0.overlaps(hour) } && !marks.contains { hour.contains($0) }
        }
        var out: [Range<Int>] = []
        var i = 0
        while i < empty.count {
            guard empty[i] else { i += 1; continue }
            var j = i
            while j < empty.count, empty[j] { j += 1 }
            if j - i >= Swift.max(2, least) { out.append(first + i..<first + j) }
            i = j
        }
        folds = out
        (knotMinutes, knotPoints) = Self.knots(first: first, last: last, hourHeight: hourHeight, bandHeight: bandHeight,
                                               folds: out, room: room)
    }

    /// The stretched ruler, worked out once: within each open hour, from each minute that needs
    /// room to the next (or to the hour's end), the larger of the even length and the room asked.
    private static func knots(first: Int, last: Int, hourHeight: Double, bandHeight: Double,
                              folds: [Range<Int>], room: [Int: Double]) -> ([Double], [Double]) {
        let asked = room.filter { $0.value > 0 && $0.key >= first * 60 && $0.key < last * 60 }
        guard !asked.isEmpty else { return ([], []) }
        var mins: [Double] = [Double(first * 60)], pts: [Double] = [0]
        var y = 0.0
        var h = first
        while h < last {
            if let f = folds.first(where: { $0.lowerBound == h }) {
                y += bandHeight
                h = f.upperBound
                mins.append(Double(h * 60)); pts.append(y)
                continue
            }
            let start = h * 60, end = start + 60
            let inside = asked.keys.filter { $0 >= start && $0 < end }.sorted()
            var at = start
            for m in inside {
                if m > at {
                    y += Double(m - at) / 60 * hourHeight
                    mins.append(Double(m)); pts.append(y)
                }
                let next = inside.first { $0 > m } ?? end
                y += max(Double(next - m) / 60 * hourHeight, asked[m] ?? 0)
                mins.append(Double(next)); pts.append(y)
                at = next
            }
            if at < end {
                y += Double(end - at) / 60 * hourHeight
                mins.append(Double(end)); pts.append(y)
            }
            h += 1
        }
        return (mins, pts)
    }

    /// The fold this minute falls in, if any (its ends included).
    public func fold(at minute: Int) -> Range<Int>? {
        folds.first { $0.lowerBound * 60 < minute && minute < $0.upperBound * 60 }
    }

    /// True for an hour whose label and ruling are folded away. The fold's first hour keeps its line.
    public func hides(hour h: Int) -> Bool { folds.contains { h > $0.lowerBound && h < $0.upperBound } }

    /// Is the half hour after `h` inside a fold?
    public func hidesHalf(after h: Int) -> Bool { folds.contains { $0.contains(h) } }

    /// Points from the top of the page.
    public func y(_ minute: Double) -> Double {
        if !knotMinutes.isEmpty { return stretched(minute) }
        var y = 0.0
        var at = Double(first * 60)
        for f in folds {
            let a = Double(f.lowerBound * 60), b = Double(f.upperBound * 60)
            if minute <= a { break }
            y += (a - at) / 60 * hourHeight
            if minute < b { return y + (minute - a) / (b - a) * bandHeight }
            y += bandHeight
            at = b
        }
        return y + (minute - at) / 60 * hourHeight
    }

    public var height: Double { y(Double(last * 60)) }

    /// How tall the hour from `h` is drawn (taller than `hourHeight` where it's stretched).
    public func height(ofHour h: Int) -> Double { y(Double((h + 1) * 60)) - y(Double(h * 60)) }

    private func stretched(_ minute: Double) -> Double {
        var lo = 0, hi = knotMinutes.count - 1
        guard minute > knotMinutes[lo] else { return (minute - knotMinutes[lo]) / 60 * hourHeight }
        guard minute < knotMinutes[hi] else { return knotPoints[hi] + (minute - knotMinutes[hi]) / 60 * hourHeight }
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if knotMinutes[mid] <= minute { lo = mid } else { hi = mid }
        }
        let (m0, m1) = (knotMinutes[lo], knotMinutes[lo + 1])
        return knotPoints[lo] + (minute - m0) / (m1 - m0) * (knotPoints[lo + 1] - knotPoints[lo])
    }
}
