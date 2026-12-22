import Testing
@testable import MiraFeatures

/// Back links after Search (final recheck F10): one link, naming where she came from.
@Suite("Back trail")
struct BackTrailTests {
    @Test func fromTheNotebookSearchGoesBackToTheNotebook() {
        var b = BackTrail()
        b.go(from: .notebook, to: .search)
        #expect(b.previous == .notebook)
        #expect(b.back() == .notebook)
    }

    @Test func comingBackFromAResultSearchStillNamesWhereItWasOpened() {
        var b = BackTrail()
        b.go(from: .today, to: .search)
        b.go(from: .search, to: .vision, forResult: true)
        #expect(b.fromSearch)
        #expect(b.backToSearch() == .search)
        #expect(!b.fromSearch)
        #expect(b.previous == .today)
    }

    @Test func goingOnFromAResultLetsSearchGo() {
        var b = BackTrail()
        b.go(from: .calendar, to: .search)
        b.go(from: .search, to: .vision, forResult: true)
        b.go(from: .vision, to: .library)
        #expect(!b.fromSearch)
        b.go(from: .library, to: .inbox)
        #expect(b.previous == .library)
    }

    @Test func toolToToolGoesBackStepByStep() {
        var b = BackTrail()
        b.go(from: .today, to: .inbox)
        b.go(from: .inbox, to: .search)
        #expect(b.previous == .inbox)
        #expect(b.back() == .inbox)
        #expect(b.previous == .today)
        // Search › Inbox › Search again doesn't pile up.
        b.go(from: .inbox, to: .search)
        b.go(from: .search, to: .inbox)
        #expect(b.previous == .today)
    }
}
