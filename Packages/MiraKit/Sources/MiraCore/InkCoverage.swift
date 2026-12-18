import Foundation

/// Whether a line Mira read is still written on the page. When the ink under a line is erased,
/// its margin note goes too (the filed item stays). Works on stroke bounds, so it's cheap.
public enum InkCoverage {
    /// True when the strokes still cover at least `fraction` of the line's width, counting only
    /// strokes whose middle sits inside the line's band.
    public static func stillWritten(_ line: LineBounds, strokes: [LineBounds], fraction: Double = 0.3) -> Bool {
        guard line.width > 0 else { return false }
        let top = line.y - line.height * 0.25, bottom = line.y + line.height * 1.25
        let spans = strokes.compactMap { s -> (Double, Double)? in
            let mid = s.y + s.height / 2
            guard mid >= top, mid <= bottom else { return nil }
            let a = max(s.x, line.x), b = min(s.x + s.width, line.x + line.width)
            return b > a ? (a, b) : nil
        }.sorted { $0.0 < $1.0 }
        var covered = 0.0, end = -Double.infinity
        for (a, b) in spans {
            if a > end { covered += b - a; end = b } else if b > end { covered += b - end; end = b }
        }
        return covered / line.width >= fraction
    }
}
