import Testing
@testable import MiraCore

/// Build 14 review, Y: Search listed done tasks before open ones. Open things come first, then
/// done tasks, and each group keeps the order the match gave it.
@Suite("Search: open tasks before done")
struct SearchOpenFirstTests {
    let today = LocalDay(iso: "2026-12-17")!

    @Test func openTasksComeBeforeDoneOnes() {
        let docs = [
            SearchDoc(id: "done1", kind: .item, title: "call the vet", isDone: true),
            SearchDoc(id: "open1", kind: .item, title: "call the bank"),
            SearchDoc(id: "done2", kind: .item, title: "call mum", isDone: true),
            SearchDoc(id: "open2", kind: .item, title: "call the dentist"),
        ]
        let hits = docs.map { SearchHit(doc: $0, score: 1) }
        #expect(Search.openFirst(hits).map(\.id) == ["open1", "open2", "done1", "done2"])
    }

    @Test func keepsTheMatchOrderWithinEachGroup() {
        let docs = [
            SearchDoc(id: "vet-done", kind: .item, title: "vet", isDone: true),
            SearchDoc(id: "vet-visit", kind: .item, title: "vet visit"),
            SearchDoc(id: "vet-bill", kind: .item, title: "pay the vet bill"),
            SearchDoc(id: "vet-old", kind: .item, title: "book the vet again", isDone: true),
        ]
        let ran = Search.run("vet", in: docs, today: today)
        let open = ran.filter { !$0.doc.isDone }.map(\.id)
        let done = ran.filter(\.doc.isDone).map(\.id)
        #expect(Search.openFirst(ran).map(\.id) == open + done)
        // The exact title match scores highest, yet waits behind the open ones.
        #expect(ran.first?.id == "vet-done")
        #expect(Search.openFirst(ran).first?.id == "vet-visit")
    }

    @Test func thingsThatAreNotTasksStayWhereTheyWere() {
        let docs = [
            SearchDoc(id: "note", kind: .note, title: "vet notes"),
            SearchDoc(id: "task", kind: .item, title: "vet", isDone: true),
            SearchDoc(id: "person", kind: .person, title: "Vera"),
        ]
        let hits = docs.map { SearchHit(doc: $0, score: 1) }
        #expect(Search.openFirst(hits).map(\.id) == ["note", "person", "task"])
    }

    @Test func nothingDoneLeavesTheOrderAlone() {
        let hits = ["a", "b", "c"].map { SearchHit(doc: SearchDoc(id: $0, kind: .item, title: $0), score: 1) }
        #expect(Search.openFirst(hits).map(\.id) == ["a", "b", "c"])
        #expect(Search.openFirst([]).isEmpty)
    }

    @Test func aDocIsOpenUnlessSaidOtherwise() {
        #expect(SearchDoc(id: "x", kind: .item, title: "x").isDone == false)
    }
}
