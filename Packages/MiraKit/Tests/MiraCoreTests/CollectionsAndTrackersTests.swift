import Testing
@testable import MiraCore

struct SourceMatcherTests {
    @Test(arguments: [
        ("Books", CollectionSource.openLibrary, ItemType.book),
        ("my TBR", .openLibrary, .book),
        ("Films", .tmdb, .film),
        ("Movies to watch", .tmdb, .film),
        ("TV shows", .tmdb, .show),
        ("Anime", .aniList, .anime),
        ("Manga", .aniList, .manga),
        ("Podcasts", .iTunes, .podcast),
        ("Audiobooks", .iTunes, .audiobook),
        ("Video games", .wikipediaGames, .game),
        ("Vinyl records", .appleMusic, .music),
        ("Recipes", .recipes, .recipe),
        ("Paintings I love", .artInstitute, .art),
    ])
    func namesMatchTheirOneSource(name: String, source: CollectionSource, type: ItemType) {
        #expect(SourceMatcher.match(name) == SourceMatch(source, type))
    }

    @Test func booksNeverOfferAnime() {
        #expect(SourceMatcher.match("Books")?.source != .aniList)
        #expect(SourceMatcher.match("Anime")?.source != .openLibrary)
        #expect(SourceMatcher.match("Audiobooks")?.source == .iTunes)
    }

    @Test(arguments: ["Rocks", "Plants", "Board games", "Sneakers", "Party ideas", "Coffee mugs"])
    func noCatalogueMeansAPhotoList(name: String) {
        #expect(SourceMatcher.match(name) == nil)
        #expect(SourceMatcher.source(for: name).source == .photoList)
    }

    @Test func noSpotify() {
        #expect(!CollectionSource.allCases.map(\.rawValue).contains { $0.lowercased().contains("spotify") })
    }
}

struct ThingTrackerTests {
    @Test func unitsFollowTheItemType() {
        #expect(ThingUnit.of(.book).unit == "pages")
        #expect(ThingUnit.of(.show).unit == "episodes")
        #expect(ThingUnit.of(.anime).unit == "episodes")
        #expect(ThingUnit.of(.manga).unit == "chapters")
        #expect(ThingUnit.of(.podcast).unit == "episodes")
        #expect(ThingUnit.of(.film).isYes && ThingUnit.of(.film).prompt == "watched")
        #expect(ThingUnit.of(.game).isYes && ThingUnit.of(.game).prompt == "played today")
        #expect(ThingUnit.of(.other).prompt == "done today")
    }

    @Test func asksToFinishOnceAtTheEnd() {
        #expect(!ThingRules.shouldAskToFinish(type: .book, total: 320, logged: 300, isDone: false, alreadyAsked: false))
        #expect(ThingRules.shouldAskToFinish(type: .book, total: 320, logged: 320, isDone: false, alreadyAsked: false))
        #expect(ThingRules.shouldAskToFinish(type: .book, total: 320, logged: 340, isDone: false, alreadyAsked: false))
        #expect(!ThingRules.shouldAskToFinish(type: .book, total: 320, logged: 340, isDone: false, alreadyAsked: true))
        #expect(!ThingRules.shouldAskToFinish(type: .book, total: 320, logged: 340, isDone: true, alreadyAsked: false))
        #expect(!ThingRules.shouldAskToFinish(type: .book, total: nil, logged: 900, isDone: false, alreadyAsked: false))
        #expect(ThingRules.shouldAskToFinish(type: .film, total: nil, logged: 1, isDone: false, alreadyAsked: false))
        #expect(!ThingRules.shouldAskToFinish(type: .game, total: nil, logged: 1, isDone: false, alreadyAsked: false))
    }

    @Test func startingAddsTheStartTagQuietly() {
        #expect(ThingRules.tagsOnStart(["To be read", "Want to buy"], start: "Reading", finish: "Completed") == ["To be read", "Want to buy", "Reading"])
        #expect(ThingRules.tagsOnStart(["Reading"], start: "Reading", finish: "Completed") == nil)
        #expect(ThingRules.tagsOnStart(["Completed"], start: "Reading", finish: "Completed") == nil)
        #expect(ThingRules.tagsOnStart(["To be read"], start: nil, finish: "Completed") == nil)
    }

    @Test func finishingSwapsTheStartTagForTheFinishTag() {
        #expect(ThingRules.tagsOnFinish(["Want to buy", "Reading"], start: "Reading", finish: "Completed") == ["Want to buy", "Completed"])
        #expect(ThingRules.tagsOnFinish(["Completed"], start: "Reading", finish: "Completed") == nil)
        #expect(ThingRules.tagsOnFinish(["Reading"], start: "Reading", finish: nil) == nil)
    }

    @Test func tagGuessesAndOldStatusWords() {
        #expect(CollectionTags.guessStart(["To be read", "Reading", "Completed"]) == "Reading")
        #expect(CollectionTags.guessFinish(["To be read", "Reading", "Completed"]) == "Completed")
        #expect(CollectionTags.guessFinish(["Want to watch", "Watched"]) == "Watched")
        #expect(CollectionTags.guessStart(["Want to watch", "Watched"]) == nil)
        #expect(CollectionTags.word(forStatus: "in progress", type: .book) == "Reading")
        #expect(CollectionTags.word(forStatus: "gave away", type: .book) == "Gave away")
        #expect(CollectionTags.starter(for: .book) == ["To be read", "Reading", "Completed"])
    }
}

struct CalendarCountTests {
    let today = LocalDay(year: 2026, month: 12, day: 18)!  // a Friday
    func e(_ t: String, _ m: Int, _ d: Int, _ y: Int = 2026) -> CalendarCount.Event { .init(title: t, day: LocalDay(year: y, month: m, day: d)!) }

    var events: [CalendarCount.Event] {
        [e("Date night 🌙", 12, 4), e("date night at Zuni", 12, 16), e("DATE NIGHT", 12, 19),
         e("Date night", 11, 28), e("Dinner with Zoya", 12, 17), e("date-night planning", 12, 15),
         e("Date night", 1, 10)]
    }

    @Test func countsThisMonth() {
        #expect(CalendarCount.count(events, phrase: "date night", period: .month, today: today) == 3)
    }

    @Test func countsThisWeek() {
        // Mon Dec 14 to Sun Dec 20.
        #expect(CalendarCount.count(events, phrase: "Date Night", period: .week, today: today) == 2)
        // A week from Sunday: Sun Dec 13 to Sat Dec 19.
        #expect(CalendarCount.count(events, phrase: "date night", period: .week, today: today, weekStart: .sunday) == 2)
    }

    @Test func countsThisYear() {
        #expect(CalendarCount.count(events, phrase: "date night", period: .year, today: today) == 5)
    }

    @Test func emptyPhraseCountsNothing() {
        #expect(CalendarCount.count(events, phrase: "  ", period: .year, today: today) == 0)
    }

    @Test func periodRanges() {
        #expect(CountPeriod.month.range(around: today) == LocalDay(year: 2026, month: 12, day: 1)!...LocalDay(year: 2026, month: 12, day: 31)!)
        #expect(CountPeriod.year.range(around: LocalDay(year: 2028, month: 2, day: 29)!) == LocalDay(year: 2028, month: 1, day: 1)!...LocalDay(year: 2028, month: 12, day: 31)!)
        #expect(CountPeriod.month.range(around: LocalDay(year: 2028, month: 2, day: 10)!).upperBound == LocalDay(year: 2028, month: 2, day: 29)!)
    }
}
