import Testing
@testable import MiraCore

@Suite("Search")
struct SearchTests {
    let today = LocalDay(iso: "2026-12-17")!
    var docs: [SearchDoc] {
        [
            SearchDoc(id: "1", kind: .item, title: "call the vet", day: today.adding(days: 1)),
            SearchDoc(id: "2", kind: .note, title: "club zine ideas", body: "a vet column, recipes"),
            SearchDoc(id: "3", kind: .person, title: "Zoya"),
            SearchDoc(id: "4", kind: .item, title: "veterans day parade", day: today.adding(days: 20)),
            SearchDoc(id: "5", kind: .item, title: "design review", day: today),
        ]
    }

    @Test func titleStartsRankFirstAndBodiesCount() {
        let hits = Search.run("vet", in: docs, today: today)
        #expect(hits.map(\.id) == ["4", "1", "2"])
    }

    @Test func everyWordMustMatch() {
        #expect(Search.run("vet parade", in: docs, today: today).map(\.id) == ["4"])
        #expect(Search.run("vet zebra", in: docs, today: today).isEmpty)
    }

    @Test func kindFilters() {
        #expect(Search.run("zoya", in: docs, kinds: [.note], today: today).isEmpty)
        #expect(Search.run("zoya", in: docs, kinds: [.person], today: today).map(\.id) == ["3"])
    }

    @Test func datePhrasesNarrowToDays() {
        #expect(Search.run("tomorrow", in: docs, today: today).map(\.id) == ["1"])
        #expect(Search.run("this week", in: docs, today: today).map(\.id).sorted() == ["1", "5"])
        #expect(Search.run("vet this week", in: docs, today: today).map(\.id) == ["1"])
    }

    @Test func emptyQueryFindsNothing() {
        #expect(Search.run("   ", in: docs, today: today).isEmpty)
    }
}
