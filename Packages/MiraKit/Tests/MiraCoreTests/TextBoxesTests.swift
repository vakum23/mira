import Testing
@testable import MiraCore

/// Typed text never sits on handwriting (astrid, Dec 21): where each typed line lands on the page.
@Suite("Typed boxes and ink")
struct TextBoxesTests {
    typealias Box = TextBoxes.Box
    typealias Band = TextBoxes.Band

    /// Writing on iPad's 54-point lines, whose first line starts at 30: row `r`, with a tail
    /// hanging `tail` points below the rule.
    func written(_ r: Int, x: Double = 90, width: Double = 200, tail: Double = 0) -> LineBounds {
        LineBounds(x: x, y: 30 + Double(r) * 54 + 20, width: width, height: 34 + tail)
    }
    func bands(_ ink: [LineBounds]) -> [Band] { TextBoxes.bands(ink, lineHeight: 54, top: 30, left: 74, right: 700) }
    let line = Box(height: 0.5)

    /// No box of `p` covers any ink, beyond the small tolerance.
    func clear(_ p: TextBoxes.Placed, _ boxes: [Box], _ ink: [Band]) -> Bool {
        zip(p.lines, boxes).allSatisfy { $1.isClear(at: $0, of: ink) }
    }

    @Test func inkIsMeasuredInRuledLines() {
        let b = bands([written(1), written(4)])
        #expect(b.count == 2)
        #expect(abs(b[0].top - (1 + 20.0 / 54)) < 0.001 && abs(b[0].bottom - 2) < 0.001)
        // The same ink drawn smaller, on iPhone's 44-point lines, is on the same lines.
        let s = 44.0 / 54
        let phone = [written(1), written(4)].map {
            LineBounds(x: $0.x * s, y: 30 + ($0.y - 30) * s, width: $0.width * s, height: $0.height * s)
        }
        let p = TextBoxes.bands(phone, lineHeight: 44, top: 30)
        #expect(zip(b, p).allSatisfy { abs($0.top - $1.top) < 0.001 && abs($0.bottom - $1.bottom) < 0.001 })
    }

    @Test func overlappingStrokesJoinAndMarginsAndBadBoundsAreLeftOut() {
        #expect(bands([written(1), written(1, x: 300), written(1, x: 720), written(1, x: 5, width: 40)]).count == 1)
        #expect(bands([written(1, x: 720), written(1, x: 5, width: 40)]).isEmpty)
        #expect(bands([LineBounds(x: .infinity, y: .infinity, width: 0, height: 0)]).isEmpty)
    }

    @Test func aPageWithNothingOverlappingIsUnchanged() {
        let ink = bands([written(8), written(9)])
        let p = TextBoxes.place(heading: Box(), lines: [line, Box(height: 1.4), line], ink: ink)
        #expect(p.heading == 0)
        #expect(p.lines == [1, 2, 4])
        #expect(TextBoxes.place(lines: [line, line], ink: []).lines == [1, 2])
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
        #expect(TextBoxes.place(lines: boxes, ink: []).lines == [1, 2, 3])
        #expect(TextBoxes.place(lines: boxes, ink: bands([written(2)])).lines == [1, 3, 4])
        #expect(TextBoxes.place(lines: boxes, ink: []).lines == [1, 2, 3])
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
        let p = TextBoxes.place(heading: Box(), lines: [line], field: line, ink: [])
        #expect(p.field == 2 && p.fieldPlace == nil && p.endPlace == nil)
        let empty = TextBoxes.place(lines: [], field: line, typing: .heading, ink: [])
        #expect(empty.field == 0 && empty.fieldPlace == nil)
    }

    @Test func tappingInkTypesOnTheNextClearLineBelow() {
        let ink = bands([written(2), written(3), written(8)])
        let p = TextBoxes.place(lines: [line, Box(height: 0.5, minRow: 9)], field: line, typing: .near(2), ink: ink)
        #expect(p.field == 4 && p.fieldIndex == 1 && p.fieldPlace == 4)
        #expect(p.lines == [1, 9])
        // On a typed line: under it, never pushing it.
        #expect(TextBoxes.place(lines: [line, line], field: line, typing: .near(1), ink: []).field == 3)
        // A clear line is used as it is.
        #expect(TextBoxes.place(lines: [line], field: line, typing: .near(6), ink: ink).field == 6)
    }

    @Test func typingThatWrapsMovesTheTypedLinesBelowIt() {
        let below = Box(height: 0.5, minRow: 5)
        let p = TextBoxes.place(lines: [below], field: Box(height: 1.4), typing: .near(4), ink: [])
        #expect(p.field == 4 && p.lines == [6])
        #expect(p.end == 7)
    }

    @Test func aPageFullOfInkKeepsEveryLineInOrder() {
        let ink = bands((0..<3000).map { written($0 % 60, x: 80 + Double($0 % 500)) })
        let boxes = Array(repeating: line, count: 40)
        let p = TextBoxes.place(lines: boxes, field: line, ink: ink)
        #expect(clear(p, boxes, ink))
        #expect(p.lines == Array(60..<100))
    }
}
