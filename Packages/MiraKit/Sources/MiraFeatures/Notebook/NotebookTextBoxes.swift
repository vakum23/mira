import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
#if canImport(PencilKit)
import PencilKit
#endif

/// The rows of a notebook page: its heading, typed lines and the type field, each a box of whole
/// ruled lines sitting clear of the ink (`TextBoxes`).
///
/// Everything is worked out inside the layout pass, from the rows' real wrapped heights: no
/// measured size goes back into the view's state, so a turn of the iPad can't set off a loop.
/// Where things landed is left in `placed`, a plain object nothing on screen watches, for the
/// actions that need it (Return, Parse, the zoom box).
struct TypedRows: Layout {
    /// One ruled line.
    let step: CGFloat
    /// The typed column, in from the row's edges: ink wholly outside it is in a margin.
    let leading: CGFloat
    let trailing: CGFloat
    /// The writing on the page, in this device's page points.
    let ink: TextBoxes.Ink
    var typing: TextBoxes.Typing = .end
    /// The page is at least this many rows, with `spare` free ones under the typing.
    var minRows = 0
    var spare = 0
    var placed: PlacedRows?

    enum Part: Equatable {
        /// The first row; `words` when the page has a heading, which keeps clear of ink too.
        case heading(words: Bool)
        case line(minRow: Int)
        case field
    }

    struct PartKey: LayoutValueKey {
        static let defaultValue: Part = .line(minRow: 0)
    }

    private struct Arranged {
        var placed: TextBoxes.Placed
        /// The top row and row count of each subview.
        var spots: [(row: Int, rows: Int)]
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> Arranged {
        let left = Double(leading), right = Double(max(leading + 1, width - trailing))
        var heading: TextBoxes.Box?
        var headingRows = 1
        var lines: [TextBoxes.Box] = []
        var field: TextBoxes.Box?
        for view in subviews {
            let size = view.dimensions(in: ProposedViewSize(width: width, height: nil))
            // How far across the words really go, with a little room; the whole column if unsaid.
            let end = size[explicit: .wordsEnd].map { min(right, Double($0) + 8) } ?? right
            var box = TextBoxes.Box(height: Double(size.height / step), left: left, right: end)
            switch view[PartKey.self] {
            case .heading(let words):
                box.ascender = TextBoxes.headingAscender
                headingRows = box.rows
                if words { heading = box }
            case .line(let minRow):
                box.minRow = minRow
                lines.append(box)
            case .field:
                box.right = right
                box.avoidsMarks = true
                field = box
            }
        }
        let p = TextBoxes.place(heading: heading, lines: lines, field: field, typing: typing, left: left, right: right, ink: ink)
        var next = 0
        let spots = subviews.map { view -> (row: Int, rows: Int) in
            switch view[PartKey.self] {
            case .heading: return (p.heading, headingRows)
            case .line:
                defer { next += 1 }
                return (p.lines[next], lines[next].rows)
            case .field: return (p.field ?? p.nextRow, field?.rows ?? 1)
            }
        }
        return Arranged(placed: p, spots: spots)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let rows = max(minRows, arrange(subviews, width: width).placed.end + spare)
        return CGSize(width: width, height: CGFloat(rows) * step)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let a = arrange(subviews, width: bounds.width)
        for (view, spot) in zip(subviews, a.spots) {
            view.place(at: CGPoint(x: bounds.minX, y: bounds.minY + CGFloat(spot.row) * step),
                       proposal: ProposedViewSize(width: bounds.width, height: CGFloat(spot.rows) * step))
        }
        placed?.set(a.placed)
    }
}

extension HorizontalAlignment {
    private enum WordsEnd: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context.width }
    }
    /// Where a typed line's words end across its row, for `TypedRows`.
    static let wordsEnd = HorizontalAlignment(WordsEnd.self)
}

extension View {
    /// Marks the words of a typed line, whose real width decides which ink is under them.
    func typedWords() -> some View { alignmentGuide(.wordsEnd) { $0.width } }
    func typedPart(_ part: TypedRows.Part) -> some View { layoutValue(key: TypedRows.PartKey.self, value: part) }
}

/// Where the last layout put everything typed. Not observed: writing it never redraws the page.
final class PlacedRows: @unchecked Sendable {
    private let lock = NSLock()
    private var value: TextBoxes.Placed?

    func set(_ p: TextBoxes.Placed) { lock.withLock { value = p } }
    var now: TextBoxes.Placed? { lock.withLock { value } }
}

extension PageInk {
    private static var writing: [UUID: (Date, [InkStroke])] = [:]

    /// The writing on a page that typed lines keep clear of: every stroke but the highlighter,
    /// which is meant to go over words. Read once after each save, like the strokes' bounds.
    static func writing(_ page: Page?) -> [InkStroke] {
        guard let page, let data = page.drawing, !data.isEmpty else { return [] }
        if let c = writing[page.id], c.0 == page.updatedAt { return c.1 }
        var out: [InkStroke] = []
        #if canImport(PencilKit)
        out = writing(try? PKDrawing(data: data))
        #endif
        writing[page.id] = (page.updatedAt, out)
        return out
    }

    #if canImport(PencilKit)
    static func writing(_ drawing: PKDrawing?) -> [InkStroke] {
        let lh = Double(NotebookView.Layout.inkLineHeight)
        return (drawing?.strokes ?? []).filter { $0.ink.inkType != .marker }.map { s in
            let r = s.renderBounds
            let b = LineBounds(x: r.minX, y: r.minY, width: r.width, height: r.height)
            // Letters are most of a page and their box is enough. A partly erased stroke's points
            // include what's gone, so its box is used too.
            guard s.mask == nil, InkStroke.needsPoints(b, lineHeight: lh) else { return InkStroke(bounds: b) }
            return InkStroke(bounds: b, points: s.path.map { p in
                let at = p.location.applying(s.transform)
                return InkStroke.Point(at.x, at.y)
            }, lineHeight: lh)
        }
    }
    #endif

    /// Where each typed line starts in the ink's points when the page isn't on screen (Parse from
    /// the Library): each line counted as one row of about its length, enough to put them in order.
    static func typedTops(_ page: Page) -> [Double] {
        let lh = Double(NotebookView.Layout.inkLineHeight), top = Double(NotebookView.Layout.top)
        let left = Double(NotebookView.Layout.inkGutter)
        func box(_ words: String, _ minRow: Int, _ point: Double) -> TextBoxes.Box {
            TextBoxes.Box(height: 0.6, minRow: minRow, left: left, right: left + min(560, Double(words.count) * point + 12))
        }
        let p = TextBoxes.place(heading: page.heading.map { box($0, 0, 15) },
                                lines: zip(page.textLines, page.textLineRows).map { box($0.text, $1, 9) },
                                ink: TextBoxes.Ink(writing(page), lineHeight: lh, top: top))
        return p.lines.map { top + Double($0) * lh }
    }
}
