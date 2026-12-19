import Testing
@testable import MiraCore

struct ZoomTrackTests {
    func track() -> ZoomTrack { ZoomTrack(x: 60, y: 100, width: 200, lineHeight: 52, left: 60, right: 600) }

    @Test func writingMovesAlongTheLine() {
        var t = track()
        t.advance(by: 150)
        #expect(t.x == 218 && t.y == 100)
    }

    @Test func theEndOfTheLineStartsTheNext() {
        var t = track()
        t.advance(by: 150); t.advance(by: 150); t.advance(by: 150)
        #expect(t.x == 60)
        #expect(t.y == 152)
    }

    @Test func backGoesToTheLineAbove() {
        var t = track()
        t.back()
        #expect(t.y == 48)
        #expect(t.x == 400)
        t.back()
        #expect(t.x == 280 && t.y == 48)
    }

    @Test func boxPointsLandScaledOnThePage() {
        let t = track()
        let p = t.pagePoint(boxX: 400, boxY: 104, scale: 4)
        #expect(p.x == 160 && p.y == 126)
    }

    @Test func theWindowFitsInsideTheBand() {
        let t = ZoomTrack(x: 10, y: 0, width: 900, lineHeight: 50, left: 60, right: 400)
        #expect(t.x == 60)
        #expect(t.width == 340)
    }

    /// Notebook review (UI 13): the window stays between the first writing line and the last.
    @Test func theWindowStaysOnThePage() {
        var t = ZoomTrack(x: 60, y: 100, width: 200, lineHeight: 52, left: 60, right: 600, top: 100, bottom: 204)
        t.back()
        #expect(t.y == 100 && t.x == 60)
        t.newLine()
        #expect(t.y == 152)
        t.newLine()
        #expect(t.y == 152)
        t.advance(by: 500); t.advance(by: 500)
        #expect(t.y == 152)
        // The page grows: the window may go on.
        t.limit(top: 100, bottom: 256)
        t.newLine()
        #expect(t.y == 204)
        // A window opened below the page is brought back onto it.
        let low = ZoomTrack(x: 60, y: 900, width: 200, lineHeight: 52, left: 60, right: 600, top: 100, bottom: 204)
        #expect(low.y == 152)
    }
}
