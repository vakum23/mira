import Foundation
import Testing
@testable import MiraCore

@Suite("Titles that start with an emoji")
struct EmojiTitleTests {
    @Test func aLeadingEmojiGetsAGap() {
        #expect("🌤morning routine".emojiSpaced == "🌤 morning routine")
        #expect("🌙night routine".emojiSpaced == "🌙 night routine")
        #expect("❤️yoga".emojiSpaced == "❤️ yoga")
        #expect("👩‍💻📚study".emojiSpaced == "👩‍💻📚 study")
        #expect("🎂30th birthday".emojiSpaced == "🎂 30th birthday")
    }

    @Test func otherTitlesAreLeftAlone() {
        for t in ["🌙 night routine", "lunch", "9am call", "#1 fan", "🌙", "", "dinner 🍝", "🎉!"] { #expect(t.emojiSpaced == t) }
    }
}

@Suite("Marks and emoji that names start with")
struct LeadingEmojiTests {
    @Test func aLeadingDoneMarkIsDropped() {
        #expect("✅ call the dentist".emojiSpaced == "call the dentist")
        #expect("☑️ call the dentist".withoutDoneMark == "call the dentist")
        #expect("☑call".withoutDoneMark == "call")
        #expect("✅🌿water plants".emojiSpaced == "🌿 water plants")
    }

    @Test func otherMarksAndWordsStay() {
        for t in ["✅", "buy ✅ stickers", "🌿 water", "", "lunch", " spaced"] { #expect(t.withoutDoneMark == t) }
    }

    @Test func aNameAndItsEmojiComeApart() {
        #expect("🌿 peace".leadingEmoji == "🌿")
        #expect("🌿 peace".withoutLeadingEmoji == "peace")
        #expect("👩‍💻zoya".leadingEmoji == "👩‍💻")
        #expect("👩‍💻zoya".withoutLeadingEmoji == "zoya")
        #expect("❤️ mom".withoutLeadingEmoji == "mom")
    }

    @Test func aNameWithNoEmojiOrOnlyOneStaysWhole() {
        #expect("peace".leadingEmoji == nil)
        #expect("peace".withoutLeadingEmoji == "peace")
        #expect("7 eleven".leadingEmoji == nil)
        #expect("🌿".withoutLeadingEmoji == "🌿")
        #expect("".withoutLeadingEmoji == "")
    }

    @Test func anEmojiNameIsFoundInPlainWords() {
        #expect(NameMatch.mentions("lunch with peace", name: "🌿 peace"))
        #expect(!NameMatch.mentions("peaceful day", name: "🌿 peace"))
    }
}

@Suite("What a person's page says about them")
struct PersonAboutTests {
    @Test func theRoleShowsOnceAndTheCheckInOnItsOwn() {
        let a = PersonAbout("friend\nclosest friend\nCheck in every 10 days.")
        #expect(a.role == "closest friend")
        #expect(a.notes == nil)
        #expect(a.checkIn == "Check in every 10 days")
        #expect(PersonAbout("friend · closest friend. Check in every 10 days.") == a)
    }

    @Test func notesStayApartFromTheRole() {
        let a = PersonAbout("friend\nMet at work. Loves plants.\nCheck in every week.")
        #expect(a.role == "friend")
        #expect(a.notes == "Met at work. Loves plants.")
        #expect(a.checkIn == "Check in every week")
        #expect(PersonAbout("sister\nmy sister’s best friend from college").notes != nil)
    }

    @Test func plainAndEmptyOnes() {
        #expect(PersonAbout("family").role == "family")
        #expect(PersonAbout("family\nFamily").notes == nil)
        #expect(PersonAbout("Check in every week.").role == nil)
        let none = PersonAbout("")
        #expect(none.role == nil && none.notes == nil && none.checkIn == nil)
    }
}

@Suite("Collections and covers")
struct CoverLookupTests {
    @Test func countsReadAsWords() {
        #expect(CollectionCount.label(0, title: "🎞️ cinephile") == "No items yet")
        #expect(CollectionCount.label(12, title: "Books") == "12 books")
        #expect(CollectionCount.label(1, title: "📚 Books") == "1 book")
        #expect(CollectionCount.label(1, title: "Series") == "1 item")
        #expect(CollectionCount.label(42, title: "📚 books to read before thirty") == "42 items")
    }

    @Test func onlyTheSameBookMatches() {
        #expect(BookMatching.same("📚 Beloved", "Beloved: a novel"))
        #expect(BookMatching.same("The Book of Five Rings", "Book of five rings"))
        #expect(BookMatching.same("Cracking the Coding Interview", "Cracking the Coding Interview, 6th Edition"))
        #expect(!BookMatching.same("It", "It Ends with Us"))
        #expect(!BookMatching.same("Beloved", "Dune"))
        #expect(!BookMatching.same("", "Dune"))
    }

    @Test func anotherAuthorsBookIsNotIt() {
        #expect(BookMatching.sameAuthor("Toni Morrison", "Morrison, Toni"))
        #expect(BookMatching.sameAuthor("", "Toni Morrison") && BookMatching.sameAuthor("Toni Morrison", nil))
        #expect(!BookMatching.sameAuthor("Toni Morrison", "Frank Herbert"))
    }

    @Test func aBookNumberIsFoundInALink() {
        #expect(ISBN.find(in: "https://example.com/book/978-0-306-40615-7?x=1") == "9780306406157")
        #expect(ISBN.find(in: "isbn 0-306-40615-2") == "0306406152")
        #expect(ISBN.find(in: "https://example.com/1234567890123") == nil)
        #expect(ISBN.find(in: nil) == nil)
    }

    @Test func aMissIsForgottenAfterAFewDays() throws {
        let name = "cover-misses-\(UUID().uuidString)"
        let d = try #require(UserDefaults(suiteName: name))
        defer { d.removePersistentDomain(forName: name) }
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(!CoverMisses.isRecent("a", now: now, in: d))
        CoverMisses.remember("a", now: now, in: d)
        #expect(CoverMisses.isRecent("a", now: now.addingTimeInterval(86_400), in: d))
        #expect(!CoverMisses.isRecent("a", now: now.addingTimeInterval(5 * 86_400), in: d))
        #expect(!CoverMisses.isRecent("b", now: now, in: d))
    }
}

@Suite("Check-ins, people's groups and progress (UX review, Dec 21)")
struct CheckInAndProgressTests {
    final class P { let name: String; let role: String?; init(_ n: String, _ r: String?) { name = n; role = r } }

    @Test func howOftenACheckInIs() {
        #expect(PersonAbout("Check in every 10 days.").checkInDays == 10)
        #expect(PersonAbout("friend\nCheck in every week.").checkInDays == 7)
        #expect(PersonAbout("Check in every 2 weeks").checkInDays == 14)
        #expect(PersonAbout("Check in every month").checkInDays == 30)
        #expect(PersonAbout("friend").checkInDays == nil)
    }

    @Test func aCheckInNamesItsPerson() {
        #expect(CheckInTitle.isCheckIn("🤝 Check in with zoya"))
        #expect(CheckInTitle.isCheckIn("catch up with Kofi"))
        #expect(!CheckInTitle.isCheckIn("buy a gift for zoya"))
        #expect(CheckInTitle.person(in: "Check in with zoya", among: ["🌿 zoya", "kofi"]) == "🌿 zoya")
        #expect(CheckInTitle.person(in: "Check in with zoya and kofi", among: ["zoya", "kofi"]) == nil)
        #expect(CheckInTitle.person(in: "Check in with sam", among: ["zoya"]) == nil)
    }

    @Test func aTextSymbolNameShowsItOnce() {
        #expect("☺ ola".leadingEmoji == "☺")
        #expect("☺ ola".withoutLeadingEmoji == "ola")
    }

    @Test func manyPeopleFoldByRole() {
        let few = (0..<5).map { P("p\($0)", "friend") }
        #expect(PeopleGroups.byRole(few, role: \.role) == nil)
        let many = (0..<8).map { P("f\($0)", "friend") } + (0..<4).map { P("k\($0)", "family") } + [P("w", "work"), P("x", nil)]
        let groups = PeopleGroups.byRole(many, role: \.role)
        #expect(groups?.map(\.role) == ["Friend", "Family", "Work", "Others"])
        #expect(groups?.last?.people.map(\.name) == ["x"])
        // Two left in Family, then one: Family stays Family, not "Others" (recheck N21).
        let fewer = (0..<12).map { P("f\($0)", "friend") } + [P("k", "family")]
        #expect(PeopleGroups.byRole(fewer, role: \.role)?.map(\.role) == ["Friend", "Family"])
    }

    @Test func milestonesCountTowardProgress() {
        let p = ProjectProgress.compute([], milestones: (1, 3))
        #expect(p.percent == 33)
        let q = ProjectProgress.compute([ProgressTask(title: "a", isDone: true), ProgressTask(title: "b", isDone: false)], milestones: (1, 2))
        #expect(q.done == 1 && q.total == 2 && q.percent == 50)
        // With milestones the ring is the milestones; tasks are their own plain count (recheck N19).
        let r = ProjectProgress.compute((0..<40).map { ProgressTask(title: "t\($0)", isDone: $0 < 2) }, milestones: (3, 5))
        #expect(r.percent == 60)
        #expect(r.done == 2 && r.total == 40)
    }
}
