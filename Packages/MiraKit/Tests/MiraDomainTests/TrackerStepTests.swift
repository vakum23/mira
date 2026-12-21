#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// The one-tap buttons on a book's and a show's tile (design questions 1 and 2).
@MainActor
@Suite("Tile steps")
struct TrackerStepTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    @Test func tenPagesMovesHerPageOnAndStopsAtTheEnd() throws {
        let (t, _, _) = try commands.trackThing(ThingPick(title: "A Wrinkle in Time", type: .book, total: 256), name: "Reading",
                                                setup: ThingSetup(startAt: 40))
        let step = commands.stepForward(t, by: 10, on: today)
        #expect(step.undo.message == "Logged · Page 50 of 256")
        #expect(queries.reached(t, through: today) == 50)
        try step.undo.revert()
        #expect(queries.reached(t, through: today) == 40)
        _ = commands.logReached(t, page: 250, on: today)
        #expect(commands.stepForward(t, by: 10, on: today).askToFinish)
        #expect(queries.reached(t, through: today) == 256)
    }

    @Test func watchedItCountsOneEpisode() throws {
        let (t, _, _) = try commands.trackThing(ThingPick(title: "Harbor Nights", type: .show, total: 8), name: "Watching",
                                                setup: ThingSetup(startAt: 4))
        #expect(ShowTile.line(watched: queries.reached(t, through: today), total: 8) == "Up next · ep. 5")
        let step = commands.stepForward(t, by: 1, on: today)
        #expect(step.undo.message == "Logged · Episode 5 of 8")
        #expect(queries.reached(t, through: today) == 5)
        #expect(!step.askToFinish)
        _ = commands.logReached(t, page: 7, on: today)
        #expect(commands.stepForward(t, by: 1, on: today).askToFinish)
        #expect(ShowTile.line(watched: queries.reached(t, through: today), total: 8) == "Season finished")
    }

    @Test func dotsOnlyWhenTheyCanBeCounted() {
        #expect(ShowTile.dots(total: 8) == 8)
        #expect(ShowTile.dots(total: nil) == nil)
        #expect(ShowTile.dots(total: 0) == nil)
        #expect(ShowTile.dots(total: 120) == nil)
        #expect(ShowTile.line(watched: 3, total: nil) == "Up next · ep. 4")
    }
}
#endif
