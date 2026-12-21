import Testing
@testable import MiraCore

@Suite("Finish button words")
struct FinishWordsTests {
    @Test func namedAfterTheFinish() {
        #expect(FinishWords.button(tag: "Watched", type: .film) == "Watched it")
        #expect(FinishWords.button(tag: "Made it", type: .recipe) == "Made it")
        #expect(FinishWords.button(tag: "been", type: .other) == "Been there")
        // A general tag is named after the thing.
        #expect(FinishWords.button(tag: "Completed", type: .book) == "Read it")
        #expect(FinishWords.button(tag: "Done", type: .other) == "Finished it")
        // Her own words stay hers.
        #expect(FinishWords.button(tag: "On my shelf", type: .book) == "Mark as “On my shelf”")
    }
}
