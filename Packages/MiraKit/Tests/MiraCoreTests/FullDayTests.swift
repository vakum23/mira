import Testing
@testable import MiraCore

@Suite("A full day") struct FullDayTests {
    let all = Array(1...45)

    @Test func shortListsShowWhole() {
        #expect(FullDay.inSight(Array(1...8), done: []) == Array(1...8))
        #expect(FullDay.split(Array(1...7), limit: 5).rest.isEmpty)
    }

    @Test func openOnesComeFirst() {
        #expect(FullDay.inSight(all, done: [1, 2, 4]) == [3, 5, 6, 7, 8, 9])
    }

    @Test func aTickedRowStaysPut() {
        let before = FullDay.inSight(all, done: [])
        #expect(FullDay.inSight(all, done: [2, 3], holding: before) == before)
    }

    @Test func whenAllInSightAreDoneTheNextOnesCome() {
        let before = FullDay.inSight(all, done: [])
        #expect(FullDay.inSight(all, done: Set(before), holding: before) == [7, 8, 9, 10, 11, 12])
        // Everything done: they stay as they are.
        #expect(FullDay.inSight(all, done: Set(all), holding: before) == before)
    }

    @Test func aRowThatLeftIsReplaced() {
        #expect(FullDay.inSight(Array(2...45), done: [], holding: Array(1...6)) == Array(2...7))
    }

    @Test func splitKeepsEveryRow() {
        let s = FullDay.split(Array(1...34), limit: 5)
        #expect(s.first == Array(1...5) && s.rest == Array(6...34))
    }

    @Test func longNamesAreCounted() {
        #expect(FullDay.names(["a", "b", "c", "d"]) == "a, b, c, d")
        #expect(FullDay.names(["a", "b", "c", "d", "e"]) == "a, b, c and 2 more")
    }

    @Test func tilesKeepRoomForTheirWords() {
        // iPhone SE, a wide iPhone, then an iPad card.
        #expect(TileGrid.columns(width: 335, most: 2) == 2)
        #expect(TileGrid.columns(width: 400, most: 2) == 2)
        #expect(TileGrid.columns(width: 280, most: 2) == 1)
        #expect(TileGrid.columns(width: 335, most: 2, largeText: true) == 1)
        #expect(TileGrid.columns(width: 670, most: 3) == 3)
        #expect(TileGrid.width(span: 1, columns: 2, of: 335) == 161.5)
        #expect(TileGrid.width(span: 2, columns: 2, of: 335) == 335)
    }

    @Test func wideTilesLeaveNoHoles() {
        #expect(TileGrid.rows(spans: [1, 2, 1, 1], columns: 2) == [[0, 2], [1], [3]])
        #expect(TileGrid.rows(spans: [2, 1, 2], columns: 1) == [[0], [1], [2]])
    }
}
