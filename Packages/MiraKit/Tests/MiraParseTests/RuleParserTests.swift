import Testing
import MiraCore
@testable import MiraParse

/// The parser regression set. Real notebook lines and what each should become.
/// When a line parses wrong, add it here with the right answer, then fix the parser.
@Suite("Rule parser")
struct RuleParserTests {
    static let thursday = LocalDay(iso: "2026-12-17")!
    let context = ParseContext(
        pageDay: thursday,
        people: ["Zoya", "Maria", "Mom", "Kemi"],
        projects: ["social club", "Of All the Stars", "Puerto Rico trip"],
        habits: ["spanish lesson", "vitamins", "bible study"])

    func parse(_ line: String) -> ParsedLine { RuleParser.parse(line, context: context) }

    @Test func emphaticTaskIsForToday() {
        let p = parse("cat food for nebula!!")
        #expect(p.kind == .task)
        #expect(p.title == "cat food for nebula")
        #expect(p.day == Self.thursday)
        #expect(!p.isAnytime)
    }

    @Test func peopleAreMatched() {
        let p = parse("text zoya re: co-host")
        #expect(p.kind == .task)
        #expect(p.people == ["Zoya"])
        #expect(p.title == "text zoya re: co-host")
    }

    @Test func timeWithArrowDetail() {
        let p = parse("walk at 5:30 → 15k")
        #expect(p.startMinute == 17 * 60 + 30)
        #expect(p.title == "walk")
        #expect(p.detail == "15k")
        #expect(p.day == Self.thursday)
    }

    @Test func dayparts() {
        let p = parse("draft ch 7 after dinner")
        #expect(p.startMinute == 20 * 60)
        #expect(p.title == "draft ch 7")
    }

    @Test func eventWithTimeAndComma() {
        let p = parse("bible study 6:15, bring the journal")
        #expect(p.kind == .event)
        #expect(p.startMinute == 18 * 60 + 15)
        #expect(p.title == "bible study, bring the journal")
    }

    @Test func questionsAreUnsureAndAnytime() {
        let p = parse("wedding guest dress??")
        #expect(p.isAnytime)
        #expect(p.confidence < 0.7)
        #expect(p.needsModel)
        #expect(p.title == "wedding guest dress")
    }

    @Test func moods() {
        #expect(parse("feeling calm today").kind == .mood)
        #expect(parse("feeling calm today").mood == "calm")
        let tired = parse("tired. bed early")
        #expect(tired.kind == .mood)
        #expect(tired.mood == "tired")
    }

    @Test func habitDone() {
        let p = parse("spanish ✓")
        #expect(p.kind == .habit)
        #expect(p.habit == "spanish lesson")
    }

    @Test func hedgedLinesAreNotes() {
        let p = parse("zoya might co-host the club??")
        #expect(p.kind == .note)
        #expect(p.people == ["Zoya"])
    }

    @Test func noteMarkers() {
        let p = parse("idea: club book swap night")
        #expect(p.kind == .note)
        #expect(p.topic == "Ideas")
        #expect(p.title == "club book swap night")
    }

    @Test func birthdaysWithADate() {
        let p = parse("mom bday jan 9 → gift")
        #expect(p.day == LocalDay(iso: "2027-01-09"))
        #expect(p.people == ["Mom"])
        #expect(p.title == "mom bday")
        #expect(p.detail == "gift")
    }

    @Test func projectsAreMatched() {
        let p = parse("book the venue for the social club")
        #expect(p.project == "social club")
    }

    @Test func weekdaysAndPrepositions() {
        let p = parse("call the vet on friday at 10am")
        #expect(p.day == LocalDay(iso: "2026-12-18"))
        #expect(p.startMinute == 10 * 60)
        #expect(p.title == "call the vet")
    }

    @Test func tomorrowAndDuration() {
        let p = parse("gym tomorrow 7am for 45 min")
        #expect(p.day == LocalDay(iso: "2026-12-18"))
        #expect(p.startMinute == 7 * 60)
        #expect(p.durationMinutes == 45)
        #expect(p.title == "gym")
    }

    @Test func repeats() {
        let p = parse("spanish class every wednesday at 7pm")
        #expect(p.repeatRule == .weekly([.wednesday]))
        #expect(p.startMinute == 19 * 60)
        #expect(p.kind == .event)
        #expect(p.title == "spanish class")

        let daily = parse("vitamins every day")
        #expect(daily.repeatRule == .daily)
        #expect(daily.day == Self.thursday)
    }

    @Test func numbersAreNotDays() {
        let p = parse("venue shortlist, 3 max")
        #expect(p.day == nil)
        #expect(p.isAnytime)
        #expect(p.startMinute == nil)
    }

    @Test func shortWordsAreNotWeekdays() {
        let p = parse("we should repot the monstera")
        #expect(p.day == nil)
    }

    @Test func shortWeekdayBeforeATimeIsADay() {
        // The page is Thu Dec 17: "sat 2pm" is Saturday, and "on 9th" is a street, not Jan 9.
        let p = parse("venue tour sat 2pm, the loft on 9th")
        #expect(p.kind == .event)
        #expect(p.day == LocalDay(iso: "2026-12-19"))
        #expect(p.startMinute == 14 * 60)
        #expect(parse("dinner on the 9th").day != nil)
    }

    @Test func subjectAfterReIsNotTheDay() {
        #expect(parse("puerto rico trip in january").title == "puerto rico trip")
        #expect(parse("check in").title == "check in")
        let p = parse("call mom sunday re: jan 9")
        #expect(p.day == LocalDay(iso: "2026-12-20"))
        #expect(p.title == "call mom re: jan 9")
    }

    @Test func everyMorningRepeats() {
        #expect(parse("stretch every morning").repeatRule == .daily)
    }

    @Test func checkboxes() {
        let p = parse("[ ] return library book")
        #expect(p.kind == .task)
        #expect(p.title == "return library book")
        #expect(!p.isDone)
        #expect(parse("[x] passport photos").isDone)
    }

    @Test func suggestionLabels() {
        let p = parse("dj class saturday 2pm")
        #expect(p.kind == .event)
        #expect(p.suggestionLabel(today: Self.thursday) == "event · Sat, Dec 19 2 PM")
    }

    // astrid, Dec 19: "Ghana trip in May" got no date while "mexico trip in march" did.
    @Test func mayAfterInIsTheMonth() {
        #expect(parse("Ghana trip in May").day == LocalDay(iso: "2027-05-01"))
        #expect(parse("mexico trip in march").day == LocalDay(iso: "2027-03-01"))
        #expect(parse("visit until may").day == LocalDay(iso: "2027-05-01"))
        #expect(parse("it may rain").day == nil)
        #expect(parse("we may need a plumber").day == nil)
    }

    // Nebula import, Dec 18: a counted number before a date was read as "D mon".
    @Test func countedNumberBeforeADateStaysInTheTitle() {
        let a = parse("write chapter 5 jan 4")
        #expect(a.title == "write chapter 5")
        #expect(a.day == LocalDay(iso: "2027-01-04"))
        let b = parse("read book 19, feb 3")
        #expect(b.title.hasPrefix("read book 19"))
        #expect(b.day == LocalDay(iso: "2027-02-03"))
        let c = parse("databases, part 1 dec 22")
        #expect(c.title == "databases, part 1")
        #expect(c.day == LocalDay(iso: "2026-12-22"))
        let d = parse("essay #3 mar 10")
        #expect(d.title == "essay #3")
        #expect(d.day == LocalDay(iso: "2027-03-10"))
        // A plain "D mon" still works.
        let e = parse("dentist 9 jan")
        #expect(e.day == LocalDay(iso: "2027-01-09"))
        #expect(e.title == "dentist")
    }
}

/// Library sweep 10: a habit typed in Add keeps the days it was given.
@Suite("Habit days from Add")
struct HabitDaysFromAddTests {
    static let thursday = LocalDay(iso: "2026-12-17")!
    let context = ParseContext(pageDay: thursday, people: [], projects: [], habits: [])

    func rhythm(_ line: String) -> HabitRhythm {
        let p = RuleParser.parse(line, context: context)
        return HabitRhythm(repeat: p.repeatRule, start: p.day ?? Self.thursday)
    }

    @Test func everyMondayIsMondays() {
        #expect(rhythm("water the plants every monday") == .onDays([.monday]))
    }

    @Test func weekdaysAreMondayToFriday() {
        #expect(rhythm("stretch every weekday") == .onDays([.monday, .tuesday, .wednesday, .thursday, .friday]))
    }

    @Test func everyDayStaysDaily() {
        #expect(rhythm("vitamins every day") == .daily)
    }
}
