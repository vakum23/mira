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
                                                              photo: LibraryReviewTests.bigPicture(60, 40)), name: "Cooking")
        #expect(LibraryReviewTests.pixels(try #require(item.photo)) == (60, 40))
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

    // Dec 19, from her test on the iPad.

    @Test func swappingTheBookAfterFinishingSticks() throws {
        let (t, old) = try book()
        _ = commands.finishThing(t, on: today)
        let u = try commands.follow(t, ThingPick(title: "Maame", creator: "Jessica George", type: .book, total: 320))
        let now = try #require(queries.item(of: t))
        #expect(now.title == "Maame" && now.id != old.id)
        #expect(now.collection?.title == "Books")
        if let start = now.collection?.startTag { #expect(now.tags.contains(start)) }
        #expect(queries.thing(of: t)?.title == "Maame")
        #expect(queries.reached(t, through: today) == 0)
        #expect(t.goal == 320)
        #expect(queries.trackers().filter { $0.name == "Reading" }.count == 1)
        try u.revert()
        #expect(queries.item(of: t)?.id == old.id)
        #expect(t.goal == 256)
    }

    @Test func aReadingTrackerOffersOnlyUnfinishedBooks() throws {
        let books = queries.trackable(.book)
        #expect(!books.isEmpty)
        #expect(books.allSatisfy { $0.itemType == .book && !$0.isDone })
        #expect(queries.trackable(.show).allSatisfy { $0.itemType == .show || $0.itemType == .film })
        #expect(queries.trackable(nil).count >= books.count)
    }

    @Test func aFilmIsNeverFiledIntoShows() throws {
        let shows = try #require(queries.collection(for: .show))
        let (_, endgame, _) = try commands.trackThing(ThingPick(title: "Avengers: Endgame", type: .film, sourceID: "tmdb:movie:299534"), name: "Film study")
        #expect(endgame.collection?.id != shows.id)
        #expect(endgame.collection?.itemType == .film)
    }

    @Test func filmsAlreadyInShowsMoveOutAndCanBeTakenBack() throws {
        let shows = try #require(queries.collection(for: .show))
        let (film, _) = try commands.addItem("Avengers: Endgame", to: shows)
        film.itemType = .film
        #expect(commands.refileFilms() == 1)
        #expect(film.collection?.itemType == .film)
        #expect(film.collection?.title == "Films")
        let did = try #require(queries.miraDid().first { $0.kind == .moved })
        #expect(did.what == "Moved “Avengers: Endgame” to Films")
        #expect(commands.refileFilms() == 0)
        _ = commands.takeBack(did)
        #expect(film.collection?.id == shows.id)
    }

    @Test func twoOfEveryKindLiveSideBySide() throws {
        let before = queries.trackers().count
        for kind in [TrackerKind.mood, .water, .steps, .sleep, .mindful, .countdown, .reading, .watching, .custom] {
            let (a, _) = commands.addTracker(kind, name: "First \(kind.rawValue)")
            let (b, _) = commands.addTracker(kind, name: "Second \(kind.rawValue)")
            #expect(a.id != b.id)
            #expect(queries.trackers().contains { $0.id == a.id } && queries.trackers().contains { $0.id == b.id })
        }
        #expect(queries.trackers().count == before + 18)
        #expect(Set(queries.trackers().map(\.id)).count == queries.trackers().count)
    }

    @Test func aFilmSwappedInIsNotAlreadyWatched() throws {
        let (t, endgame, _) = try commands.trackThing(ThingPick(title: "Avengers: Endgame", type: .film), name: "Film study")
        _ = commands.logThing(t, amount: 1, on: today)
        #expect(queries.loggedThing(t, on: today))
        _ = try commands.follow(t, ThingPick(title: "Avengers: Age of Ultron", type: .film))
        #expect(queries.item(of: t)?.id != endgame.id)
        #expect(!queries.loggedThing(t, on: today), "Endgame's log counted for Age of Ultron")
        _ = commands.logThing(t, amount: 1, on: today)
        _ = commands.finishThing(t, on: today)
        #expect(queries.loggedThing(t, on: today))
        #expect(queries.item(of: t)?.isDone == true)
    }

    @Test func gameSessionsCountDaysThisWeek() throws {
        let (t, _, _) = try commands.trackThing(ThingPick(title: "Tears of the Kingdom", type: .game), name: "Playing")
        _ = commands.logThing(t, amount: 1, on: today)
        _ = commands.logThing(t, amount: 1, on: today)
        _ = commands.logThing(t, amount: 1, on: today.adding(days: -1))
        let week = today.startOfWeek(.monday)
        let expected = today.adding(days: -1) >= week ? 2 : 1
        #expect(queries.sessions(t, inWeekOf: today, weekStart: .monday) == expected)
    }
}
#endif
