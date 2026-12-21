import Foundation
import Testing
@testable import MiraCore

/// Typed text never sits on handwriting (astrid, Dec 21): where each typed line lands on the page.
@Suite("Typed boxes and ink")
struct TextBoxesTests {
    typealias Box = TextBoxes.Box

    /// Writing on iPad's 54-point lines, whose first line starts at 30: row `r`, with a tail
    /// hanging `tail` points below the rule.
    func written(_ r: Int, x: Double = 90, width: Double = 200, tail: Double = 0) -> LineBounds {
        LineBounds(x: x, y: 30 + Double(r) * 54 + 20, width: width, height: 34 + tail)
    }
    func bands(_ ink: [LineBounds]) -> TextBoxes.Ink { TextBoxes.Ink(ink.map { InkStroke(bounds: $0) }, lineHeight: 54, top: 30) }
    /// A pen stroke through these points, read as the notebook reads one.
    func stroke(_ points: [(Double, Double)]) -> InkStroke {
        let xs = points.map(\.0), ys = points.map(\.1)
        let b = LineBounds(x: xs.min()! - 2, y: ys.min()! - 2, width: xs.max()! - xs.min()! + 4, height: ys.max()! - ys.min()! + 4)
        guard InkStroke.needsPoints(b, lineHeight: 54) else { return InkStroke(bounds: b) }
        return InkStroke(bounds: b, points: points.map { InkStroke.Point($0.0, $0.1) }, lineHeight: 54)
    }
    func ring(_ a: Double, x: Double, y: Double, w: Double, h: Double) -> (Double, Double) { (x + w * cos(a), y + h * sin(a)) }
    func ink(_ strokes: [InkStroke]) -> TextBoxes.Ink { TextBoxes.Ink(strokes, lineHeight: 54, top: 30) }
    /// Typed words from the gutter to `right`, half a line tall.
    func words(_ minRow: Int = 0, to right: Double = 300) -> Box { Box(height: 0.5, minRow: minRow, left: 74, right: right) }
    /// The foot of row `r`, where words sit.
    func foot(_ r: Int) -> Double { 30 + Double(r + 1) * 54 }
    let line = Box(height: 0.5)

    /// No box of `p` covers any ink, beyond the small tolerance.
    func clear(_ p: TextBoxes.Placed, _ boxes: [Box], _ ink: TextBoxes.Ink) -> Bool {
        zip(p.lines, boxes).allSatisfy { $1.isClear(at: $0, of: ink) }
    }

    @Test func inkIsMeasuredInRuledLines() {
        // The same ink drawn smaller, on iPhone's 44-point lines, takes the same lines.
        let s = 44.0 / 54
        let pad = [written(1), written(4)]
        let phone = pad.map { InkStroke(bounds: LineBounds(x: $0.x * s, y: 30 + ($0.y - 30) * s, width: $0.width * s, height: $0.height * s)) }
        for i in [bands(pad), TextBoxes.Ink(phone, lineHeight: 44, top: 30)] {
            #expect((0..<6).map { line.isClear(at: $0, of: i) } == [true, false, true, true, false, true])
        }
    }

    @Test func marginsAndBadBoundsAreLeftOut() {
        let column = Box(height: 0.5, left: 74, right: 700)
        let margins = bands([written(1, x: 720), written(1, x: 5, width: 40)])
        #expect(column.isClear(at: 1, of: margins))
        #expect(TextBoxes.rowAfter(margins, left: 74, right: 700) == 0)
        #expect(TextBoxes.rowAfter(bands([LineBounds(x: .infinity, y: .infinity, width: 0, height: 0)])) == 0)
    }

    @Test func aPageWithNothingOverlappingIsUnchanged() {
        let ink = bands([written(8), written(9)])
        let p = TextBoxes.place(heading: Box(), lines: [line, Box(height: 1.4), line], ink: ink)
        #expect(p.heading == 0)
        #expect(p.lines == [1, 2, 4])
        #expect(TextBoxes.place(lines: [line, line], ink: TextBoxes.Ink()).lines == [1, 2])
    }

    @Test func textOverInkGoesBelowItWithNothingLost() {
        let ink = bands([written(1), written(2), written(3)])
        let boxes = [line, line, line]
        let p = TextBoxes.place(lines: boxes, ink: ink)
        #expect(p.lines == [4, 5, 6])
        #expect(clear(p, boxes, ink))
    }

    @Test func inkLandingOnABoxMovesItAndUndoingBringsItBack() {
        let boxes = [line, line, line]
        #expect(TextBoxes.place(lines: boxes, ink: TextBoxes.Ink()).lines == [1, 2, 3])
        #expect(TextBoxes.place(lines: boxes, ink: bands([written(2)])).lines == [1, 3, 4])
        #expect(TextBoxes.place(lines: boxes, ink: TextBoxes.Ink()).lines == [1, 2, 3])
    }

    @Test func aWrappedLineNeedsAllItsLinesClear() {
        let ink = bands([written(2)])
        let two = Box(height: 1.4)
        #expect(two.rows == 2)
        #expect(TextBoxes.place(lines: [two], ink: ink).lines == [3])
        #expect(TextBoxes.place(lines: [line, two], ink: ink).lines == [1, 3])
        #expect(TextBoxes.place(lines: [Box(height: 1.05)], ink: ink).lines == [1])
    }

    @Test func aTailTouchingTheNextLineDoesNotTakeIt() {
        let next = Box(height: 0.5, minRow: 2)
        #expect(TextBoxes.place(lines: [next], ink: bands([written(1)])).lines == [2])
        #expect(TextBoxes.place(lines: [next], ink: bands([written(1, tail: 14)])).lines == [2])
        // A real reach into the line does, and so does a tail where the box fills its line.
        #expect(TextBoxes.place(lines: [next], ink: bands([written(1, tail: 25)])).lines == [3])
        #expect(TextBoxes.place(lines: [Box(height: 1, minRow: 2)], ink: bands([written(1, tail: 14)])).lines == [3])
    }

    @Test func theHeadingKeepsClearToo() {
        let heading = Box(height: 0.95, ascender: TextBoxes.headingAscender)
        let p = TextBoxes.place(heading: heading, lines: [line], ink: bands([written(0)]))
        #expect(p.heading == 1)
        #expect(p.lines == [2])
        // Without a heading its line stays free, ink or not.
        #expect(TextBoxes.place(lines: [line], ink: bands([written(0)])).lines == [1])
    }

    @Test func newTypingStartsAfterTheLastInk() {
        // A gap in the writing isn't used: typing goes on under all of it.
        let ink = bands([written(1), written(5)])
        let p = TextBoxes.place(lines: [line], field: line, ink: ink)
        #expect(p.lines == [2])
        #expect(p.field == 6 && p.fieldIndex == 1 && p.fieldPlace == 6)
        #expect(p.endPlace == 6)
        // Kept with its place, it lands where the field was, and the next one follows on.
        let next = TextBoxes.place(lines: [line, Box(height: 0.5, minRow: 6)], field: line, ink: ink)
        #expect(next.lines == [2, 6])
        #expect(next.field == 7 && next.fieldPlace == nil)
    }

    @Test func withNoInkNothingIsKept() {
        let p = TextBoxes.place(heading: Box(), lines: [line], field: line, ink: TextBoxes.Ink())
        #expect(p.field == 2 && p.fieldPlace == nil && p.endPlace == nil)
        let empty = TextBoxes.place(lines: [], field: line, typing: .heading, ink: TextBoxes.Ink())
        #expect(empty.field == 0 && empty.fieldPlace == nil)
    }

    @Test func tappingInkTypesOnTheNextClearLineBelow() {
        let ink = bands([written(2), written(3), written(8)])
        let p = TextBoxes.place(lines: [line, Box(height: 0.5, minRow: 9)], field: line, typing: .near(2), ink: ink)
        #expect(p.field == 4 && p.fieldIndex == 1 && p.fieldPlace == 4)
        #expect(p.lines == [1, 9])
        // On a typed line: under it, never pushing it.
        #expect(TextBoxes.place(lines: [line, line], field: line, typing: .near(1), ink: TextBoxes.Ink()).field == 3)
        // A clear line is used as it is.
        #expect(TextBoxes.place(lines: [line], field: line, typing: .near(6), ink: ink).field == 6)
    }

    @Test func typingThatWrapsMovesTheTypedLinesBelowIt() {
        let below = Box(height: 0.5, minRow: 5)
        let p = TextBoxes.place(lines: [below], field: Box(height: 1.4), typing: .near(4), ink: TextBoxes.Ink())
        #expect(p.field == 4 && p.lines == [6])
        #expect(p.end == 7)
    }

    // MARK: Marks on typed words

    @Test func underliningTypedWordsLeavesThem() {
        for y in [foot(1) - 3, foot(1) + 6] {
            let line = stroke(stride(from: 80.0, through: 280, by: 8).map { ($0, y + 2 * sin($0 / 20)) })
            #expect(line.isMark)
            #expect(TextBoxes.place(lines: [words(), words()], ink: ink([line])).lines == [1, 2])
        }
    }

    @Test func aLineThroughTypedWordsLeavesThem() {
        let line = stroke(stride(from: 80.0, through: 280, by: 8).map { ($0, foot(1) - 14 + ($0 - 80) * 0.04) })
        #expect(TextBoxes.place(lines: [words()], ink: ink([line])).lines == [1])
    }

    @Test func aTickAtTheStartLeavesTheLine() {
        let tick = stroke([(70, foot(1) - 16), (78, foot(1) - 7), (96, foot(1) - 34)])
        #expect(TextBoxes.place(lines: [words()], ink: ink([tick])).lines == [1])
        // The same size of stroke in the middle of the words is writing.
        let middle = stroke([(170, foot(1) - 16), (178, foot(1) - 7), (196, foot(1) - 34)])
        #expect(TextBoxes.place(lines: [words()], ink: ink([middle])).lines == [2])
    }

    @Test func aLoopRoundTypedWordsLeavesThem() {
        let loop = stroke(stride(from: 0.0, through: 6.5, by: 0.2).map { ring($0, x: 180, y: foot(1) - 16, w: 120, h: 24) })
        #expect(loop.isMark)
        #expect(TextBoxes.place(lines: [words(), words(), words()], ink: ink([loop])).lines == [1, 2, 3])
    }

    @Test func realWritingIsNeverTakenForAMark() {
        // Small joined-up writing is as flat as an underline, but the pen travels much further.
        let small = stroke(stride(from: 80.0, through: 280, by: 1.5).map { ($0, foot(1) - 12 + 6 * sin($0 / 2)) })
        #expect(small.bounds.height < 18 && !small.isMark)
        #expect(TextBoxes.place(lines: [words()], ink: ink([small])).lines == [2])
        // A joined-up word with tall loops goes across, not round.
        let word = stroke(stride(from: 0.0, through: 30, by: 0.2).map { a in
            let o = ring(a, x: 90 + a * 6, y: foot(1) - 18, w: -8, h: 14)
            return (o.0, o.1)
        })
        #expect(!word.isMark)
        #expect(TextBoxes.place(lines: [words()], ink: ink([word])).lines == [2])
    }

    @Test func newTypingKeepsClearOfMarksToo() {
        let rule = stroke([(80, foot(4) - 20), (300, foot(4) - 20)])
        let field = Box(height: 0.5, left: 74, right: 700, avoidsMarks: true)
        #expect(TextBoxes.place(lines: [words()], field: field, ink: ink([rule])).field == 5)
        #expect(TextBoxes.place(lines: [words()], field: field, typing: .near(4), ink: ink([rule])).field == 5)
    }

    // MARK: Where ink really is across the page

    @Test func inkBesideAHeadingLeavesIt() {
        let heading = Box(height: 0.95, ascender: TextBoxes.headingAscender, left: 74, right: 200)
        let beside = TextBoxes.place(heading: heading, lines: [words()], ink: bands([written(0, x: 260, width: 90)]))
        #expect(beside.heading == 0 && beside.lines == [1])
        let over = TextBoxes.place(heading: heading, lines: [words()], ink: bands([written(0, x: 150, width: 90)]))
        #expect(over.heading == 1 && over.lines == [2])
    }

    @Test func aLongDiagonalOnlyTakesTheLinesItCrossesTheWordsOn() {
        // From the right of row 1 down to the left of row 6: it reaches the words near its end.
        let diagonal = stroke([(640, foot(0) + 10), (90, foot(6) - 10)])
        #expect(!diagonal.isMark && diagonal.parts.count > 8)
        let p = TextBoxes.place(lines: (0..<4).map { _ in words(to: 200) }, ink: ink([diagonal]))
        #expect(p.lines == [1, 2, 3, 4])
        #expect(!words(to: 200).isClear(at: 6, of: ink([diagonal])))
    }

    @Test func aBigLoopLeavesTheLinesInsideIt() {
        // Six lines tall: too big to be a ring round words, so only its edge counts.
        let loop = stroke(stride(from: 0.0, through: 6.4, by: 0.05).map { ring($0, x: 300, y: foot(4) - 27, w: 260, h: 170) })
        #expect(!loop.isMark)
        let inside = Box(height: 0.5, left: 150, right: 300)
        #expect((3...5).allSatisfy { inside.isClear(at: $0, of: ink([loop])) })
        #expect(!inside.isClear(at: 1, of: ink([loop])))
    }

    @Test func aPageFullOfInkKeepsEveryLineInOrder() {
        let ink = bands((0..<3000).map { written($0 % 60, x: 80 + Double($0 % 500)) })
        let boxes = Array(repeating: line, count: 40)
        let p = TextBoxes.place(lines: boxes, field: line, ink: ink)
        #expect(clear(p, boxes, ink))
        #expect(p.lines == Array(60..<100))
    }
}
