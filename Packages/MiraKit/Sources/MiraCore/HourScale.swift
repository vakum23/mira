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

    /// - Parameters:
    ///   - busy: minutes taken by something on the page.
    ///   - marks: minutes that must stay on the page (now, a note).
    ///   - least: the fewest empty hours worth folding.
    public init(first: Int, last: Int, hourHeight: Double, bandHeight: Double = 44,
                busy: [Range<Int>] = [], marks: [Int] = [], least: Int = 3) {
        self.first = first
        self.last = last
        self.hourHeight = hourHeight
        self.bandHeight = bandHeight
        guard last > first else { folds = []; return }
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
}
