import Foundation

/// One pen stroke, as much as a page needs to keep typed text clear of it: where it really runs,
/// and whether it's a mark made on typed words rather than writing.
public struct InkStroke: Equatable, Sendable {
    /// The whole stroke's box.
    public var bounds: LineBounds
    /// Where it runs, in pieces half a ruled line tall, so a long diagonal or a big loop only takes
    /// the places it crosses. A small stroke is one piece, its box.
    public var parts: [LineBounds]
    /// An underline, a line through words, or a loop round them: typed text stays under it.
    public var isMark: Bool

    public init(bounds: LineBounds, parts: [LineBounds]? = nil, isMark: Bool = false) {
        self.bounds = bounds
        self.parts = parts ?? [bounds]
        self.isMark = isMark
    }

    public struct Point: Equatable, Sendable {
        public var x: Double, y: Double
        public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    }

    /// Whether a stroke's points are worth reading: letters are small and their box says enough.
    public static func needsPoints(_ b: LineBounds, lineHeight: Double) -> Bool {
        b.width >= lineHeight * flatWidth || b.height > lineHeight
    }

    /// Reads a stroke from its points.
    public init(bounds b: LineBounds, points raw: [Point], lineHeight: Double) {
        // Points closer than this only add the hand's tremble to the length.
        var points: [Point] = []
        for p in raw where p.x.isFinite && p.y.isFinite {
            if let q = points.last, hypot(p.x - q.x, p.y - q.y) < 2 { continue }
            points.append(p)
        }
        guard points.count > 1, lineHeight > 0 else { self.init(bounds: b); return }
        self.init(bounds: b, parts: Self.pieces(points, bounds: b, step: lineHeight / 2),
                  isMark: Self.isFlat(points, b, lineHeight) || Self.isLoop(points, b, lineHeight))
    }

    private static let flatWidth = 0.8

    /// An underline or a line through words: wide, under a third of a line tall, and drawn straight
    /// across. Small joined-up writing is as flat, but its pen travels much further than its width.
    static func isFlat(_ p: [Point], _ b: LineBounds, _ lh: Double) -> Bool {
        b.width >= lh * flatWidth && b.height <= lh / 3 && length(p) <= b.width * 1.25
    }

    /// A loop round words: it goes once round its own middle, about as far as its box's edge, and is
    /// a few lines tall at most. A joined-up word starts at one side and ends at the other.
    static func isLoop(_ p: [Point], _ b: LineBounds, _ lh: Double) -> Bool {
        guard b.width >= lh * 1.5, b.height >= lh * 0.4, b.height <= lh * 4,
              length(p) <= (b.width + b.height) * 2.6 else { return false }
        let cx = b.x + b.width / 2, cy = b.y + b.height / 2
        var turned = 0.0
        for (a, c) in zip(p, p.dropFirst()) {
            var d = atan2((c.y - cy) / b.height, (c.x - cx) / b.width) - atan2((a.y - cy) / b.height, (a.x - cx) / b.width)
            if d > .pi { d -= 2 * .pi } else if d < -.pi { d += 2 * .pi }
            turned += d
        }
        return abs(turned) >= 1.7 * .pi && abs(turned) <= 2.7 * .pi
    }

    private static func length(_ p: [Point]) -> Double {
        zip(p, p.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
    }

    private static func pieces(_ p: [Point], bounds b: LineBounds, step: Double) -> [LineBounds] {
        // Half the pen's width, which the points leave out.
        let xs = p.map(\.x), ys = p.map(\.y)
        let pad = min(step / 2, max(0, (b.width - (xs.max()! - xs.min()!)) / 2, (b.height - (ys.max()! - ys.min()!)) / 2))
        // A new piece each time the pen crosses into another half line, so the two sides of a loop
        // stay two pieces and its middle stays free.
        var out: [(row: Int, l: Double, r: Double, t: Double, b: Double)] = []
        func add(_ x: Double, _ y: Double) {
            let k = Int((y / step).rounded(.down))
            if let o = out.last, o.row == k {
                out[out.count - 1] = (k, min(o.l, x), max(o.r, x), min(o.t, y), max(o.b, y))
            } else {
                out.append((k, x, x, y, y))
            }
        }
        add(p[0].x, p[0].y)
        for (a, c) in zip(p, p.dropFirst()) {
            // Steps small enough that a fast stroke's far-apart points miss nothing between them.
            let n = min(400, max(1, Int((hypot(c.x - a.x, c.y - a.y) / (step / 4)).rounded(.up))))
            for i in 1...n {
                let f = Double(i) / Double(n)
                add(a.x + (c.x - a.x) * f, a.y + (c.y - a.y) * f)
            }
        }
        return out.map { o in
            LineBounds(x: o.l - pad, y: o.t - pad, width: o.r - o.l + 2 * pad, height: o.b - o.t + 2 * pad)
        }
    }
}
