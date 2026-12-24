import Testing
import MiraCore
@testable import MiraParse

/// Every add form reads the day and time the same way, and the words it used leave the title.
/// Real-world phrases, read on Thursday Dec 17.
@Suite("Date and time words leave the title")
struct WhenWordsTests {
    static let thursday = LocalDay(iso: "2026-12-17")!
    let context = ParseContext(pageDay: thursday, people: ["Mom"], projects: [], habits: [])

    func parse(_ line: String) -> ParsedLine { RuleParser.parse(line, context: context) }

    @Test(arguments: [
        ("dentist appointment wednesday 3pm to 4pm", "dentist appointment", "2026-12-23", 15 * 60, 60),
        ("team sync friday 3-4pm", "team sync", "2026-12-18", 15 * 60, 60),
        ("yoga tomorrow 6:30pm - 7:45pm", "yoga", "2026-12-18", 18 * 60 + 30, 75),
        ("lunch with sam friday from 12 to 1:30pm", "lunch with sam", "2026-12-18", 12 * 60, 90),
        ("haircut saturday 10am-11am", "haircut", "2026-12-19", 10 * 60, 60),
        ("call with the bank monday 9 to 10am", "call with the bank", "2026-12-21", 9 * 60, 60),
        ("night shift friday 10pm to 2am", "night shift", "2026-12-18", 22 * 60, 240),
    ])
    func rangesBecomeStartAndLength(_ line: String, _ title: String, _ day: String, _ start: Int, _ length: Int) {
        let p = parse(line)
        #expect(p.title == title)
        #expect(p.day == LocalDay(iso: day))
        #expect(p.startMinute == start)
        #expect(p.durationMinutes == length)
    }

    @Test(arguments: [
        ("Call mom Friday at 6pm", "Call mom", "2026-12-18", 18 * 60),
        ("send photos tomorrow", "send photos", "2026-12-18", nil),
        ("pay rent on the 1st", "pay rent", "2027-01-01", nil),
        ("Pick up dry cleaning tomorrow morning", "Pick up dry cleaning", "2026-12-18", 9 * 60),
        ("renew passport by jan 15", "renew passport", "2027-01-15", nil),
        ("Book flights next tuesday at 9:30am", "Book flights", "2026-12-22", 9 * 60 + 30),
        ("dinner at noon today", "dinner", "2026-12-17", 12 * 60),
    ] as [(String, String, String, Int?)])
    func dayAndTimeWordsGo(_ line: String, _ title: String, _ day: String, _ start: Int?) {
        let p = parse(line)
        #expect(p.title == title)
        #expect(p.day == LocalDay(iso: day))
        #expect(p.startMinute == start)
    }

    @Test func wordsThatAreNotWhenStay() {
        #expect(parse("read chapter 5").title == "read chapter 5")
        #expect(parse("check in with the team").title == "check in with the team")
        #expect(parse("buy 2 lemons").title == "buy 2 lemons")
    }
}

@Suite("Time spans")
struct TimeSpanLabelTests {
    @Test func spansReadAsSaid() {
        #expect(Labels.timeSpan(start: 15 * 60, length: 60) == "3 – 4 PM")
        #expect(Labels.timeSpan(start: 11 * 60, length: 120) == "11 AM – 1 PM")
        #expect(Labels.timeSpan(start: 22 * 60, length: 240) == "10 PM – 2 AM")
        #expect(Labels.timeSpan(start: 18 * 60 + 30, length: 75) == "6:30 – 7:45 PM")
        #expect(Labels.timeSpan(start: 15 * 60, length: nil) == "3 PM")
    }
}

/// Spans of days give a sensible day, never Anytime, except "this week", which names no day and
/// waits in Anytime under This week (build 14, 5.8). Read on Thursday Dec 17.
@Suite("Span words give a day")
struct SpanWordsTests {
    let context = ParseContext(pageDay: LocalDay(iso: "2026-12-17")!, people: [], projects: [], habits: [])

    @Test(arguments: [
        ("plan the party next week", "plan the party", "2026-12-21"),
        ("sort the closet this month", "sort the closet", "2026-12-17"),
        ("send the invoice by friday", "send the invoice", "2026-12-18"),
        ("clean the garage this weekend", "clean the garage", "2026-12-19"),
        ("visit grandma over the weekend", "visit grandma", "2026-12-19"),
        ("pay the card by the end of the month", "pay the card", "2026-12-31"),
        ("file expenses end of month", "file expenses", "2026-12-31"),
        ("wrap the draft by end of the week", "wrap the draft", "2026-12-18"),
        ("start a garden next month", "start a garden", "2027-01-01"),
        ("hike next weekend", "hike", "2026-12-26"),
    ])
    func spans(_ line: String, _ title: String, _ day: String) {
        let p = RuleParser.parse(line, context: context)
        #expect(p.title == title)
        #expect(p.day == LocalDay(iso: day))
        #expect(!p.isAnytime)
    }

    /// Build 14, 5.8: "this week" leaves the title and gives no day.
    @Test func thisWeekIsAnytime() {
        let p = RuleParser.parse("book a dentist visit this week", context: context)
        #expect(p.title == "book a dentist visit")
        #expect(p.day == nil)
        #expect(p.isAnytime)
    }

    @Test func weekendOnASundayIsToday() {
        let sunday = ParseContext(pageDay: LocalDay(iso: "2026-12-20")!, people: [], projects: [], habits: [])
        #expect(RuleParser.parse("laundry this weekend", context: sunday).day == LocalDay(iso: "2026-12-20"))
    }

    @Test func wordsAboutWeeksThatAreNotWhenStay() {
        #expect(RuleParser.parse("look over the weekly budget", context: context).title.contains("budget"))
        #expect(RuleParser.parse("read chapter 3", context: context).isAnytime)
    }
}
