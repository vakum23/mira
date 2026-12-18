import Testing
@testable import MiraCore

struct InkCoverageTests {
    let line = LineBounds(x: 100, y: 200, width: 400, height: 40)

    @Test func aWrittenLineStays() {
        let words = [LineBounds(x: 100, y: 205, width: 120, height: 30), LineBounds(x: 240, y: 200, width: 200, height: 36)]
        #expect(InkCoverage.stillWritten(line, strokes: words))
    }

    @Test func anErasedLineGoes() {
        #expect(!InkCoverage.stillWritten(line, strokes: []))
        // Only a stray dot left behind.
        #expect(!InkCoverage.stillWritten(line, strokes: [LineBounds(x: 300, y: 210, width: 8, height: 8)]))
    }

    @Test func inkOnOtherLinesDoesNotCount() {
        let below = [LineBounds(x: 100, y: 320, width: 400, height: 36)]
        #expect(!InkCoverage.stillWritten(line, strokes: below))
    }

    @Test func overlappingStrokesAreNotCountedTwice() {
        let same = Array(repeating: LineBounds(x: 100, y: 205, width: 60, height: 30), count: 10)
        #expect(!InkCoverage.stillWritten(line, strokes: same))
    }
}
