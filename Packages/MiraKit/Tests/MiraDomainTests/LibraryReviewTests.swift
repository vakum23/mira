#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData
import ImageIO
import UniformTypeIdentifiers

/// Design/feature-review/06-library.md: collections, their trackers and Trash.
@MainActor
@Suite("Library review")
struct LibraryReviewTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func book() throws -> (Tracker, CollectionItem) {
        let pick = ThingPick(title: "Quokka Harbour", creator: "A. Writer", type: .book, total: 300)
        let (t, item, _) = try commands.trackThing(pick, name: "Reading", setup: ThingSetup(startAt: 40))
        return (t, item)
    }

    // MARK: Deleting a collection asks about its trackers

    @Test func keepingTrackersLeavesThemOnTheirOwnCopy() throws {
        let (t, item) = try book()
        let books = try #require(item.collection)
        #expect(queries.trackers(following: books).contains { $0.id == t.id })
        item.title = "Quokka Harbour (renamed)"
        let undo = commands.delete(books, alsoTrackers: false, today: today)
        // The tracker stays on Today and reads its own copy, with the newest title.
        #expect(t.deletedAt == nil)
        #expect(queries.item(of: t) == nil)
        #expect(queries.thing(of: t)?.title == "Quokka Harbour (renamed)")
        try undo.revert()
        #expect(books.deletedAt == nil)
        #expect(queries.item(of: t)?.id == item.id)
    }

    @Test func deletingThemTooPutsTheTrackersInTrashWithTheCollection() throws {
        let (t, item) = try book()
        let books = try #require(item.collection)
        let undo = commands.delete(books, alsoTrackers: true, today: today)
        #expect(t.deletedAt != nil)
        #expect(!queries.trackers().contains { $0.id == t.id })
        try undo.revert()
        #expect(t.deletedAt == nil && books.deletedAt == nil)

        // Restoring the collection from Trash brings its trackers back too.
        _ = commands.delete(books, alsoTrackers: true, today: today)
        let trashed = try #require(queries.trashAll().first { if case .collection(let c) = $0 { c.id == books.id } else { false } })
        _ = commands.restore(trashed)
        #expect(t.deletedAt == nil)
    }

    @Test func emptyTrashNeverDeletesAThingALiveTrackerFollows() throws {
        let (t, item) = try book()
        let books = try #require(item.collection)
        let (other, _) = try commands.addItem("Quokka Sequel", to: books)
        let otherID = other.id
        _ = commands.delete(books, alsoTrackers: false, today: today)
        // One Commands, as the app has: the purge waits on it for the toast to close.
        let trash = commands
        _ = trash.emptyAllTrash()
        trash.commitPendingPurge()
        // The followed thing survives, out of the deleted collection; the rest is gone.
        let kept = try #require(queries.collectionItem(id: item.id))
        #expect(kept.collection == nil)
        #expect(queries.item(of: t)?.id == item.id)
        #expect(queries.thing(of: t)?.title == "Quokka Harbour")
        #expect(((try? context.fetch(FetchDescriptor<CollectionItem>(predicate: #Predicate { $0.id == otherID }))) ?? []).isEmpty)
    }

    // MARK: One whole-word rule for a person's name

    @Test func aNameIsMatchedAsAWholeWord() {
        #expect(NameMatch.mentions("call Al about the van", name: "Al"))
        #expect(!NameMatch.mentions("Buy salt", name: "Al"))
        #expect(!NameMatch.mentions("also this", name: "al"))
        #expect(NameMatch.mentions("lunch with @zoya", name: "Zoya"))
        #expect(NameMatch.mentions("Dinner with Mary Ann!", name: "mary ann"))
        #expect(!NameMatch.mentions("Mary Anne's cake", name: "Mary Ann"))
        #expect(NameMatch.mentioned(in: "call Al and Sam", among: ["Al", "Sam", "Sal"]) == ["Al", "Sam"])
    }

    @Test func theBirthdayGiftIdeaNamesHerAsAWord() throws {
        let (al, _) = try commands.addPerson(name: "Quokal")
        _ = try commands.add(EntryDraft(title: "buy salt quokals", isAnytime: true))
        #expect(queries.giftIdea(for: al) == nil)
        let (gift, _) = try commands.add(EntryDraft(title: "scarf for Quokal", isAnytime: true))
        #expect(queries.giftIdea(for: al)?.id == gift.id)
    }

    @Test func twoPeopleWithOneNameAreTaggedOnce() throws {
        let (first, _) = try commands.addPerson(name: "Quosam")
        _ = try commands.addPerson(name: "Quosam")
        let found = queries.people(named: ["quosam", "Nobody"])
        #expect(found.map(\.id) == [first.id])
    }

    // MARK: A removed thing goes to Trash

    @Test func aRemovedThingCanBeRestoredAndIsPurgedWithTrash() throws {
        let (c, _) = try commands.addCollection(title: "Quokka shelf", style: .shelf)
        let (i, _) = try commands.addItem("Quokka tales", to: c)
        let id = i.id
        _ = commands.remove(i)
        let trashed = try #require(queries.trashAll().first { if case .item(let x) = $0 { x.id == id } else { false } })
        #expect(trashed.what == "from Quokka shelf")
        _ = commands.restore(trashed)
        #expect(i.deletedAt == nil)
        _ = commands.remove(i)
        let trash = commands
        _ = trash.emptyAllTrash()
        trash.commitPendingPurge()
        #expect(((try? context.fetch(FetchDescriptor<CollectionItem>(predicate: #Predicate { $0.id == id }))) ?? []).isEmpty)
    }

    @Test func aThingInADeletedCollectionComesBackWithIt() throws {
        let (c, _) = try commands.addCollection(title: "Quokka shelf", style: .shelf)
        let (i, _) = try commands.addItem("Quokka tales", to: c)
        _ = commands.delete(c)
        #expect(!queries.trashAll().contains { if case .item(let x) = $0 { x.id == i.id } else { false } })
    }

    // MARK: A deleted person

    @Test func aPersonInTrashIsLeftOffEverything() throws {
        let (zo, _) = try commands.addPerson(name: "Quozoya")
        var d = EntryDraft(title: "picnic plans", day: today)
        d.people = [zo]
        let (e, _) = try commands.add(d)
        _ = commands.delete(zo)
        #expect(e.livePeople.isEmpty)
        #expect(EntryDraft(e).people.isEmpty)
        #expect(try MiraFile(everythingIn: context).tasks.first { $0.title == "picnic plans" }.map { $0.people ?? [] } == [])
        // Editing while she's in Trash keeps the link, so Restore brings her back on it.
        var edit = EntryDraft(e)
        edit.title = "picnic plans, Sunday"
        _ = try commands.save(e, draft: edit)
        let trashed = try #require(queries.trashAll().first { if case .person(let p) = $0 { p.id == zo.id } else { false } })
        _ = commands.restore(trashed)
        #expect(e.livePeople.map(\.id) == [zo.id])
    }

    // MARK: Item states

    @Test func setAsideWordsAndShelfOrder() throws {
        let (c, _) = try commands.addCollection(title: "Quokka books", style: .shelf)
        c.startTag = "Reading"; c.finishTag = "Read"
        let (waiting, _) = try commands.addItem("Waiting", to: c)
        let (gone, _) = try commands.addItem("Gone", to: c, tags: ["Abandoned"])
        let (done, _) = try commands.addItem("Done", to: c, tags: ["Read"])
        let (now, _) = try commands.addItem("Now", to: c, tags: ["Reading"])
        #expect(gone.isSetAside && !gone.isWaiting)
        #expect(waiting.isWaiting)
        #expect(CollectionItem.shelfOrder([gone, waiting, done, now]).map(\.title) == ["Now", "Done", "Waiting", "Gone"])
    }

    // MARK: Photos are kept small

    /// A big PNG, as a camera or a link's picture gives.
    static func bigPicture(_ w: Int = 4000, _ h: Int = 3000) -> Data {
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for i in 0..<40 {
            ctx.setFillColor(red: CGFloat(i % 7) / 7, green: CGFloat(i % 5) / 5, blue: CGFloat(i % 3) / 3, alpha: 1)
            ctx.fill(CGRect(x: i * 97 % w, y: i * 61 % h, width: 700, height: 500))
        }
        let out = NSMutableData()
        let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
        CGImageDestinationFinalize(dest)
        return out as Data
    }

    static func pixels(_ data: Data) -> (Int, Int) {
        let src = CGImageSourceCreateWithData(data as CFData, nil)!
        let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as! [CFString: Any]
        return (p[kCGImagePropertyPixelWidth] as! Int, p[kCGImagePropertyPixelHeight] as! Int)
    }

    @Test func everyPhotoWriteIsCappedInPixels() throws {
        let big = Self.bigPicture()
        let (c, _) = try commands.addCollection(title: "Recipes", style: .shelf)
        let (i, _) = try commands.addPhotoItem("Miso soup", photo: big, link: " https://example.com/miso ", to: c)
        let kept = try #require(i.photo)
        #expect(Self.pixels(kept) == (1200, 900))
        #expect(kept.count < big.count)
        #expect(i.link == "https://example.com/miso")

        // From Today's tracker flow too.
        let (_, item, _) = try commands.trackThing(ThingPick(title: "Ramen", type: .recipe, link: "https://example.com/ramen", photo: big))
        #expect(Self.pixels(try #require(item.photo)) == (1200, 900))

        // Bytes that aren't a picture aren't kept.
        #expect(PhotoShrink.shrink(Data("not a picture".utf8)) == nil)
        // The widget's copy is small.
        #expect(Self.pixels(try #require(PhotoShrink.thumbnail(kept))).0 == 300)
    }

    @Test func oldBigPhotosShrinkAFewAtATime() throws {
        let big = Self.bigPicture(2400, 1600)
        let (c, _) = try commands.addCollection(title: "Plants", style: .shelf)
        let items = try (0..<3).map { n in try commands.addItem("Fern \(n)", to: c).0 }
        for i in items { i.photo = big }
        try context.save()
        #expect(commands.shrinkOldPhotos(limit: 2) == 2)
        #expect(commands.shrinkOldPhotos(limit: 2) == 1)
        #expect(commands.shrinkOldPhotos() == 0)
        for i in items { #expect(Self.pixels(i.photo!) == (1200, 800)) }
    }

    // MARK: The Now strip logs as Today's tile does

    @Test func loggingToTheEndAsksToFinish() throws {
        let (t, item) = try book()
        let (_, ask) = commands.logThing(t, amount: 10, on: today)
        #expect(!ask)
        if let start = item.collection?.startTag { #expect(item.tags.contains(start)) }
        let (_, end) = commands.logThing(t, amount: 250, on: today)
        #expect(end)
        #expect(queries.asksToFinish(t, through: today))
    }
}
#endif
