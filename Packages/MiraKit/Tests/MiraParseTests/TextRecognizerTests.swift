#if canImport(Vision)
import Testing
import MiraCore
@testable import MiraParse

@Suite("Reading handwriting")
struct TextRecognizerTests {
    @Test func piecesOnOneLineJoinLeftToRight() {
        let pieces = [
            RecognizedLine(text: "today", bounds: LineBounds(x: 300, y: 12, width: 90, height: 40), confidence: 0.9),
            RecognizedLine(text: "call the vet", bounds: LineBounds(x: 10, y: 8, width: 260, height: 44), confidence: 0.8),
            RecognizedLine(text: "buy milk", bounds: LineBounds(x: 10, y: 80, width: 200, height: 40), confidence: 1),
        ]
        let lines = TextRecognizer.joinPieces(pieces)
        #expect(lines.map(\.text) == ["call the vet today", "buy milk"])
        #expect(lines[0].confidence == 0.8)
    }

    @Test func theGuessWithMoreKnownWordsWins() {
        let known = Set(TextRecognizer.plannerWords)
        let pick = TextRecognizer.best([("call the let today", 0.6), ("call the vet today", 0.5)], known: known)
        #expect(pick?.0 == "call the vet today")
        // A tie keeps Vision's own first guess.
        #expect(TextRecognizer.best([("buy milk", 0.6), ("bay milk", 0.5)], known: known)?.0 == "buy milk")
    }
}
#endif
