import Testing
@testable import MiraCore

struct SimilarTasksTests {
    @Test func checkInsGatherUnderTheirPhrase() {
        let titles = ["Check in with Ama", "buy milk", "check in with Kofi", "Check in with Esi", "call the bank about it",
                      "Call the bank later today", "Check in"]
        let g = SimilarTasks.groups(titles.enumerated().map { (id: $0.offset, title: $0.element) })
        #expect(g.count == 1)
        #expect(g[0].name == "Check in with")
        #expect(g[0].ids == [0, 2, 3])
    }

    @Test func twoAreNotAGroup() {
        let g = SimilarTasks.groups([(id: 1, title: "pay the rent now"), (id: 2, title: "pay the phone bill")])
        #expect(g.isEmpty)
    }
}
