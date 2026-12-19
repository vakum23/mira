import Foundation

/// Whether a line Mira read is still written on the page. When the ink under a line is erased,
/// its margin note goes too (the filed item stays). Works on stroke bounds, so it's cheap.
public enum InkCoverage {
    /// True when the strokes still cover at least `fraction` of the line's width, counting only
    /// strokes whose middle sits inside the line's band.
    public static func stillWritten(_ line: LineBounds, strokes: [LineBounds], fraction: Double = 0.3) -> Bool {
        guard line.width > 0 else { return false }
        let spans = covering(line, strokes: strokes).map { s in
            (max(s.x, line.x), min(s.x + s.width, line.x + line.width))
        }.sorted { $0.0 < $1.0 }
        var covered = 0.0, end = -Double.infinity
        for (a, b) in spans {
            if a > end { covered += b - a; end = b } else if b > end { covered += b - end; end = b }
        }
        return covered / line.width >= fraction
    }

    /// The strokes over a line: their middle sits inside the line's band and they overlap it.
    public static func covering(_ line: LineBounds, strokes: [LineBounds]) -> [LineBounds] {
        let top = line.y - line.height * 0.25, bottom = line.y + line.height * 1.25
        return strokes.filter { s in
            let mid = s.y + s.height / 2
            guard mid >= top, mid <= bottom else { return false }
            return min(s.x + s.width, line.x + line.width) > max(s.x, line.x)
        }
    }

    /// Which strokes cover a line, as text: the same strokes (put back by Undo) give the same
    /// answer, other writing in the same place doesn't. Nil when nothing covers it.
    public static func fingerprint(_ line: LineBounds, strokes: [LineBounds]) -> String? {
        let over = covering(line, strokes: strokes)
        guard !over.isEmpty else { return nil }
        func r(_ v: Double) -> String { String(Int((v * 2).rounded())) }
        return over.map { "\(r($0.x)),\(r($0.y)),\(r($0.width)),\(r($0.height))" }.sorted().joined(separator: ";")
    }
}
