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

    /// QA, Dec 19: words match at word starts, so "art" doesn't find "start" or "party".
    @Test func wordsMatchAtWordStarts() {
        let d = [SearchDoc(id: "a", kind: .item, title: "start the party"), SearchDoc(id: "b", kind: .item, title: "art class")]
        #expect(Search.run("art", in: d, today: today).map(\.id) == ["b"])
    }

    /// QA, Dec 19: a bare number, a month or a half-typed name is searched as words, not a day.
    @Test func onlyRealDatePhrasesNarrowToDays() {
        let d = [SearchDoc(id: "c", kind: .collection, title: "ch 7 notes"),
                 SearchDoc(id: "j", kind: .person, title: "June"),
                 SearchDoc(id: "s", kind: .person, title: "Sarah"),
                 SearchDoc(id: "x", kind: .item, title: "dentist", day: LocalDay(iso: "2026-12-24")!)]
        #expect(Search.run("ch 7", in: d, today: today).map(\.id) == ["c"])
        #expect(Search.run("june", in: d, today: today).map(\.id) == ["j"])
        #expect(Search.run("sa", in: d, today: today).map(\.id) == ["s"])
        #expect(Search.run("dec 24", in: d, today: today).map(\.id) == ["x"])
    }

    @Test func emptyQueryFindsNothing() {
        #expect(Search.run("   ", in: docs, today: today).isEmpty)
    }
}
