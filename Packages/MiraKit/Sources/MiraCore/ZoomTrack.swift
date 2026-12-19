import Foundation

/// Where the notebook's zoom box writes on the page (GoodNotes style): a window one line tall
/// that moves along the line as you write, then on to the next line. Page coordinates, points.
public struct ZoomTrack: Equatable, Sendable {
    /// The window's left edge and the top of its line.
    public var x: Double
    public var y: Double
    /// How much of the page the box covers.
    public var width: Double
    public var lineHeight: Double
    /// The writable band of the page (gutter to margin rule).
    public var left: Double
    public var right: Double
    /// The top of the first writing line and the bottom of the last: the window stays between
    /// them, so it never moves up into the heading or off the bottom of the page.
    public var top: Double
    public var bottom: Double

    public init(x: Double, y: Double, width: Double, lineHeight: Double, left: Double, right: Double,
                top: Double = -.infinity, bottom: Double = .infinity) {
        self.left = left
        self.right = max(right, left + 40)
        self.width = min(width, self.right - left)
        self.lineHeight = lineHeight
        self.top = top
        self.bottom = max(bottom, top + lineHeight)
        self.x = min(max(x, left), self.right - 20)
        self.y = min(max(y, top), self.bottom - lineHeight)
    }

    /// The last line's top.
    var lastLine: Double { bottom - lineHeight }

    /// Moves on after writing `used` points of page width, with a small word gap. Past the end of
    /// the line it starts the next one.
    public mutating func advance(by used: Double, gap: Double = 8) {
        x += max(used, 0) + gap
        if x > right - width * 0.35 { newLine() }
    }

    /// Steps back along the line, or to the end of the line above.
    public mutating func back() {
        if x - left < 1 {
            // Already at the start of the first line: nowhere to go.
            guard y - lineHeight >= top - 0.5 else { return }
            y -= lineHeight
            x = max(left, right - width)
        } else {
            x = max(left, x - width * 0.6)
        }
    }

    public mutating func forward() {
        advance(by: width * 0.6, gap: 0)
    }

    /// The start of the next line. On the last line it stays put, at its start.
    public mutating func newLine() {
        x = left
        y = min(y + lineHeight, lastLine)
    }

    /// The page grew or shrank (rows added, a turn): keeps the window on the page.
    public mutating func limit(top: Double, bottom: Double) {
        self.top = top
        self.bottom = max(bottom, top + lineHeight)
        y = min(max(y, top), lastLine)
    }

    /// Page point for a point in the box, where the box is `scale` times larger than the page.
    public func pagePoint(boxX: Double, boxY: Double, scale: Double) -> (x: Double, y: Double) {
        (x + boxX / scale, y + boxY / scale)
    }
}
