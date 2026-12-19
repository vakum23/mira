#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// The tracker walkthrough (Design/tracker-flow), end to end on the sample world.
@MainActor
@Suite("Tracker flow")
struct TrackerFlowDomainTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func book() throws -> (Tracker, CollectionItem) {
        let pick = ThingPick(title: "A Wrinkle in Time", creator: "Madeleine L'Engle", type: .book, total: 256)
        let (t, item, _) = try commands.trackThing(pick, name: "Reading",
                                                    setup: ThingSetup(startAt: 40, tile: .widget, dailyGoal: 20))
        return (t, item)
    }

    @Test func settingUpStartsWhereSheIsAndTagsTheBook() throws {
        let (t, item) = try book()
        #expect(item.collection?.title == "Books")
        #expect(queries.reached(t, through: today) == 40)
        #expect(t.config.dailyGoal == 20)
        #expect(t.config.copy?.title == "A Wrinkle in Time")
        if let start = item.collection?.startTag { #expect(item.tags.contains(start)) }
    }

    @Test func whereDidYouStopLogsTheDifference() throws {
        let (t, _) = try book()
        let (u, ask) = commands.logReached(t, page: 60, on: today)
        #expect(u.message == "Logged · Page 60 of 256")
        #expect(!ask)
        #expect(queries.runningTotal(of: t, through: today) == 20)
        #expect(queries.reached(t, through: today) == 60)
        #expect(t.config.copy?.reached == 60)
        try u.revert()
        #expect(queries.reached(t, through: today) == 40)
        #expect(commands.logReached(t, page: 256, on: today).askToFinish)
    }

    @Test func iFinishedItSwapsTheTagsAndAsksOnce() throws {
        let (t, item) = try book()
        let u = commands.finishThing(t, on: today)
        #expect(u.message == "Marked as finished")
        #expect(queries.reached(t, through: today) == 256)
        if let fin = item.collection?.finishTag { #expect(item.tags.contains(fin)) }
        if let start = item.collection?.startTag { #expect(!item.tags.contains(start)) }
        #expect(!queries.asksToFinish(t, through: today))
        try u.revert()
        #expect(queries.reached(t, through: today) == 40)
    }

    @Test func removingTheBookCanKeepItOnTheTracker() throws {
        let (t, item) = try book()
        _ = commands.logReached(t, page: 70, on: today)
        #expect(queries.trackers(following: item).map(\.id) == [t.id])
        let keep = commands.remove(item, alsoTrackers: false, today: today)
        #expect(item.deletedAt != nil)
        #expect(queries.thing(of: t)?.title == "A Wrinkle in Time")
        #expect(queries.thing(of: t)?.total == 256)
        #expect(queries.reached(t, through: today) == 70)
        try keep.revert()
        #expect(item.deletedAt == nil)
    }

    @Test func removingFromBothLeavesTheTrackerAskingWhatsNext() throws {
        let (t, item) = try book()
        let both = commands.remove(item, alsoTrackers: true, today: today)
        #expect(both.message == "Removed from both")
        #expect(queries.thing(of: t) == nil)
        #expect(t.deletedAt == nil)
        try both.revert()
        #expect(queries.thing(of: t)?.title == "A Wrinkle in Time")

        _ = commands.remove(item, alsoTrackers: true, today: today)
        let next = try commands.follow(t, ThingPick(title: "Ember Year", type: .book, total: 300), setup: ThingSetup(startAt: 0))
        #expect(next.message.hasPrefix("Now on"))
        #expect(queries.thing(of: t)?.title == "Ember Year")
        #expect(queries.reached(t, through: today) == 0)
        #expect(queries.trackers().filter { $0.name == "Reading" }.count == 1)
    }

    @Test func nothingToLookUpIsJustTheName() throws {
        let before = queries.collections().count
        let (t, _) = try commands.trackNamed("Knitting the blanket", setup: ThingSetup(startAt: 3, total: 40))
        #expect(queries.collections().count == before)
        #expect(queries.thing(of: t)?.title == "Knitting the blanket")
        #expect(queries.reached(t, through: today) == 3)
        _ = commands.logReached(t, page: 10, on: today)
        #expect(queries.reached(t, through: today) == 10)
    }

    @Test func aLinksPictureComesWithIt() throws {
        let (_, item, _) = try commands.trackThing(ThingPick(title: "Miso soup", type: .recipe, link: "https://example.com/miso",
                                                              photo: Data([1, 2, 3])), name: "Cooking")
        #expect(item.photo == Data([1, 2, 3]))
        #expect(item.link == "https://example.com/miso")
    }

    @Test func theSampleReadingTrackerKeepsItsBookWithoutACopy() throws {
        // A tracker from before the copy existed: it reads the item, then keeps a copy once it's removed.
        let reading = try #require(queries.trackers().first { $0.kind == .reading })
        let item = try #require(queries.item(of: reading))
        #expect(queries.thing(of: reading)?.title == item.title)
        _ = commands.remove(item, alsoTrackers: false, today: today)
        #expect(queries.thing(of: reading)?.title == item.title)
    }
}
#endif
