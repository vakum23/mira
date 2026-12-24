import SwiftUI
import Testing
@testable import MiraDesign
@testable import MiraFeatures

/// Build 14, 5.70: Calendar › Day on iPad in portrait had gaps beside both cards (the 300-wide
/// side column sat centred in an equal half). The schedule takes all the width the side column
/// leaves: no gap in the middle wider than the spacing, and none at the right.
@MainActor
@Suite("5.70 iPad portrait Day", .serialized)
struct DayColumnsTests {
    @Test(arguments: [700.0, 768, 820, 880])
    func portraitDayLeavesNoGapWiderThanTheSpacing(_ room: Double) throws {
        let probes = Probes()
        let laid = Host.lay(DayColumns(portrait: true) {
            Color.red.frame(height: 120).frame(maxWidth: .infinity).probe("main", probes)
        } side: {
            Color.blue.frame(height: 60).frame(maxWidth: .infinity).probe("side", probes)
        }, room: room, size: .large, scheme: .light, probes: probes)
        let main = try #require(laid.frames["main"]?.last)
        let side = try #require(laid.frames["side"]?.last)
        let spacing = DayColumns<EmptyView, EmptyView>.spacing(portrait: true)
        #expect(abs(main.minX) < 0.5, "the schedule starts at the left edge")
        #expect(side.minX - main.maxX <= spacing + 0.5, "no gap in the middle: \(side.minX - main.maxX)")
        #expect(abs(room - side.maxX) < 0.5, "no gap at the right: \(room - side.maxX)")
        #expect(abs(side.width - DayColumns<EmptyView, EmptyView>.portraitSide) < 0.5)
    }
}
