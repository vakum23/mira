import Foundation

/// Where typed lines sit on a notebook page, so typing never lands on handwriting.
///
/// Each typed line is a box of whole ruled lines. Boxes keep their order down the page and each
/// takes the first clear lines at or below its place; ink never moves. Nothing here is stored:
/// the places are worked out from the ink each time the page is laid out, so a box moves when
/// ink lands on it and old pages put themselves right.
///
/// Everything up and down is in ruled lines from the top of the first line: 0 is the heading's
/// line, and line `n` runs from `n` to `n + 1`.
public enum TextBoxes {
    /// How far writing on the line above may hang into a box's first line (a "g" or a "y").
    public static let descender = 0.3
    /// How far tall letters on the line below may reach into a box's last line.
    public static let ascender = 0.15
    /// The heading has only its underline there, so it gives way less easily.
    public static let headingAscender = 0.3

    /// A stretch of the page with writing on it.
    public struct Band: Equatable, Sendable {
        public var top: Double
        public var bottom: Double
        public init(top: Double, bottom: Double) { self.top = top; self.bottom = bottom }
    }

    /// One typed line: its real height once wrapped, and the first line it may sit on.
    public struct Box: Equatable, Sendable {
        public var height: Double
        public var minRow: Int
        public var ascender: Double

        public init(height: Double = 1, minRow: Int = 0, ascender: Double = TextBoxes.ascender) {
            self.height = height.isFinite ? height : 1
            self.minRow = max(0, minRow)
            self.ascender = ascender
        }

        /// Whole lines it takes. A hair over a line still counts as that line.
        public var rows: Int { max(1, Int((height - 0.1).rounded(.up))) }

        /// Whether the box can sit at `row`. Its words sit at the foot of their lines, so
        /// descenders may only use the empty part above them.
        public func isClear(at row: Int, of ink: [Band]) -> Bool {
            let top = Double(row) + min(TextBoxes.descender, max(0, Double(rows) - height))
            let bottom = Double(row + rows) - ascender
            return !ink.contains { $0.bottom > top && $0.top < bottom }
        }

        /// The first clear place at or below `row`.
        public func firstClear(from row: Int, of ink: [Band]) -> Int {
            // Below the last ink every line is clear, so this always ends.
            let last = max(row, Int((ink.map(\.bottom).max() ?? 0).rounded(.up)))
            var r = row
            while r < last && !isClear(at: r, of: ink) { r += 1 }
            return r
        }
    }

    /// Where the type field goes.
    public enum Typing: Equatable, Sendable {
        /// The page is empty: the line typed is its heading.
        case heading
        /// After everything on the page, typed or written.
        case end
        /// She tapped this line: here if it's clear, else the next clear line below.
        case near(Int)
    }

    public struct Placed: Equatable, Sendable {
        public var heading = 0
        /// The first line of each typed line, in order.
        public var lines: [Int] = []
        public var field: Int?
        /// Which typed line the field comes before (the count: after them all).
        public var fieldIndex = 0
        /// The line after the last typed line.
        public var linesEnd = 1
        /// The first line below everything typed and written, where new typing starts.
        public var nextRow = 1
        /// Lines used by everything typed, the field included.
        public var end = 1
        /// The line after the field.
        public var fieldEnd: Int?

        /// What to keep with a line typed in the field: its row, or nil when it lands there just by
        /// following the line before it.
        public var fieldPlace: Int?
        /// The same for a line added at the end of the page without the field (spoken).
        public var endPlace: Int?

        public init() {}
    }

    /// The ink over the typed column (`left` to `right`) as bands of ruled lines, joined where
    /// they meet. Ink wholly in the margins can't be under a typed line, so it's left out.
    public static func bands(_ ink: [LineBounds], lineHeight: Double, top: Double,
                             left: Double = -.infinity, right: Double = .infinity) -> [Band] {
        guard lineHeight > 0 else { return [] }
        let all = ink.compactMap { b -> Band? in
            guard b.x.isFinite, b.y.isFinite, b.width.isFinite, b.height.isFinite,
                  b.x < right, b.x + b.width > left else { return nil }
            return Band(top: (b.y - top) / lineHeight, bottom: (b.y + b.height - top) / lineHeight)
        }.sorted { $0.top < $1.top }
        var out: [Band] = []
        for b in all {
            if let last = out.last, b.top <= last.bottom { out[out.count - 1].bottom = max(last.bottom, b.bottom) }
            else { out.append(b) }
        }
        return out
    }

    /// The first line below the last ink.
    public static func rowAfter(_ ink: [Band]) -> Int {
        guard let bottom = ink.map(\.bottom).max() else { return 0 }
        return max(0, Int((bottom - descender).rounded(.up)))
    }

    /// Places the heading, the typed lines and the type field. With no `heading` the first line
    /// is kept for it, as on the paper.
    public static func place(heading: Box? = nil, lines: [Box], field: Box? = nil, typing: Typing = .end,
                             ink: [Band]) -> Placed {
        var out = Placed()
        out.heading = heading.map { $0.firstClear(from: 0, of: ink) } ?? 0
        let headingEnd = out.heading + (heading?.rows ?? 1)

        func flow(from start: Int, _ boxes: ArraySlice<Box>) -> (rows: [Int], end: Int) {
            var next = start
            var rows: [Int] = []
            for b in boxes {
                let r = b.firstClear(from: max(next, b.minRow), of: ink)
                rows.append(r)
                next = r + b.rows
            }
            return (rows, next)
        }

        let alone = flow(from: headingEnd, lines[...])
        out.lines = alone.rows
        out.linesEnd = alone.end
        out.nextRow = max(alone.end, rowAfter(ink))
        out.end = alone.end
        out.fieldIndex = lines.count
        out.endPlace = out.nextRow > alone.end ? out.nextRow : nil
        guard let field else { return out }

        switch typing {
        case .heading:
            out.field = 0
            out.fieldIndex = 0
        case .end:
            out.field = field.firstClear(from: out.nextRow, of: ink)
        case .near(let tapped):
            // Clear of the other typed lines too, so opening the field never pushes them.
            var r = max(tapped, headingEnd)
            while true {
                r = field.firstClear(from: r, of: ink)
                guard let hit = lines.indices.first(where: { out.lines[$0] <= r && r < out.lines[$0] + lines[$0].rows }) else { break }
                r = out.lines[hit] + lines[hit].rows
            }
            out.field = r
            out.fieldIndex = out.lines.filter { $0 < r }.count
            // What she types there can wrap onto the lines below: those move down for it.
            let below = flow(from: r + field.rows, lines[out.fieldIndex...])
            out.lines.replaceSubrange(out.fieldIndex..., with: below.rows)
            if !below.rows.isEmpty { out.linesEnd = below.end }
        }
        let fieldEnd = (out.field ?? 0) + field.rows
        out.fieldEnd = fieldEnd
        let before = out.fieldIndex > 0 ? out.lines[out.fieldIndex - 1] + lines[out.fieldIndex - 1].rows : headingEnd
        if typing != .heading, let row = out.field, row > before { out.fieldPlace = row }
        out.end = max(out.linesEnd, fieldEnd)
        return out
    }
}
