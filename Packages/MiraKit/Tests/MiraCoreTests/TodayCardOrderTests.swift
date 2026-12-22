import Testing
@testable import MiraCore

/// Build 12: Today's cards in her order, kept on the device.
@Suite("Today card order")
struct TodayCardOrderTests {
    @Test func theUsualOrderIsUnchanged() {
        let o = TodayCardOrder("")
        #expect(o == .standard)
        #expect(o.cards == [.tasks, .habits, .trackers, .fromPage])
        #expect(o.stored == "")
        // Each layout's columns, as they always were.
        #expect(o.arrange([.tasks, .habits]) == [.tasks, .habits])
        #expect(o.arrange([.fromPage, .trackers]) == [.trackers, .fromPage])
        #expect(o.arrange([.habits, .trackers, .fromPage]) == [.habits, .trackers, .fromPage])
    }

    @Test func moveUpAndDownWithinAColumn() throws {
        let col: [TodayCard] = [.habits, .trackers, .fromPage]
        let o = try #require(TodayCardOrder.standard.moving(.fromPage, by: -1, in: col))
        #expect(o.arrange(col) == [.habits, .fromPage, .trackers])
        #expect(o.arrange([.tasks, .habits]) == [.tasks, .habits])  // another column keeps its order
        let back = try #require(o.moving(.fromPage, by: 1, in: col))
        #expect(back == .standard)
        #expect(back.stored == "")
    }

    @Test func noMovePastTheEnds() {
        let col: [TodayCard] = [.tasks, .fromPage]
        #expect(TodayCardOrder.standard.moving(.tasks, by: -1, in: col) == nil)
        #expect(TodayCardOrder.standard.moving(.fromPage, by: 1, in: col) == nil)
        #expect(TodayCardOrder.standard.moving(.habits, by: 1, in: col) == nil)  // not in this column
    }

    @Test func aMoveSkipsACardTheColumnDoesntShow() throws {
        // On iPad portrait From your page isn't there when the page is empty.
        let o = try #require(TodayCardOrder.standard.moving(.trackers, by: -1, in: [.habits, .trackers]))
        #expect(o.cards == [.tasks, .trackers, .habits, .fromPage])
    }

    @Test func itIsSavedAndReadBack() throws {
        let o = try #require(TodayCardOrder.standard.moving(.habits, before: .tasks))
        #expect(o.stored == "habits,tasks,trackers,fromPage")
        #expect(TodayCardOrder(o.stored) == o)
        #expect(TodayCardOrder.standard.moving(.tasks, before: .habits) == nil)  // already there
    }

    @Test func anOlderOrOddStringStillReads() {
        // Unknown names left out, doubles once, and a missing card where it usually goes.
        #expect(TodayCardOrder("fromPage,ritual,tasks,fromPage").cards == [.fromPage, .tasks, .habits, .trackers])
        #expect(TodayCardOrder("habits").cards == [.tasks, .habits, .trackers, .fromPage])
        // From your page usually follows Trackers, so it goes just after it.
        #expect(TodayCardOrder("trackers,tasks").cards == [.trackers, .fromPage, .tasks, .habits])
    }
}
