import Testing
@testable import MiraCore

private func d(_ s: String) -> LocalDay { LocalDay(iso: s)! }
private let today = d("2026-12-17") // Thursday

@Suite("Labels")
struct LabelTests {
    @Test func days() {
        #expect(Labels.day(today, today: today) == "Today")
        #expect(Labels.day(d("2026-12-18"), today: today) == "Tomorrow")
        #expect(Labels.day(d("2026-12-24"), today: today) == "Thu, Dec 24")
        #expect(Labels.day(d("2027-01-09"), today: today) == "Sat, Jan 9, 2027")
    }

    @Test func times() {
        #expect(Labels.time(minute: 16 * 60 + 45) == "4:45 PM")
        #expect(Labels.time(minute: 9 * 60) == "9 AM")
        #expect(Labels.time(minute: 0) == "12 AM")
        #expect(Labels.time(minute: 12 * 60 + 30, withPeriod: false) == "12:30")
    }

    @Test func durations() {
        #expect(Labels.duration(minutes: 30) == "30m")
        #expect(Labels.duration(minutes: 60) == "1h")
        #expect(Labels.duration(minutes: 75) == "1h 15m")
    }

    @Test func repeats() {
        #expect(Labels.repeatRule(nil, today: today) == "Once")
        #expect(Labels.repeatRule(.daily, today: today) == "Every day")
        #expect(Labels.repeatRule(.weekly([.thursday, .monday]), today: today) == "Every Mon, Thu")
        let custom = RepeatRule(freq: .custom, every: 2, unit: .week, days: [.tuesday], until: d("2027-01-09"))
        #expect(Labels.repeatRule(custom, today: today) == "Every 2 weeks on Tue until Sat, Jan 9, 2027")
        #expect(Labels.repeatRule(RepeatRule(freq: .custom, every: 3, unit: .day), today: today) == "Every 3 days")
    }
}

@Suite("When parser")
struct WhenParserTests {
    @Test(arguments: [
        ("today", "2026-12-17"),
        ("tomorrow", "2026-12-18"),
        ("tmrw", "2026-12-18"),
        ("fri", "2026-12-18"),
        ("next fri", "2026-12-18"),
        ("thursday", "2026-12-24"),
        ("next week", "2026-12-21"),
        ("next month", "2027-01-01"),
        ("in 3 days", "2026-12-20"),
        ("in 2 weeks", "2026-12-31"),
        ("jan 9", "2027-01-09"),
        ("9 jan", "2027-01-09"),
        ("Dec 24", "2026-12-24"),
        ("dec 1", "2027-12-01"),
        ("june", "2027-06-01"),
        ("3/14", "2027-03-14"),
        ("3/14/28", "2028-03-14"),
        ("2027-02-01", "2027-02-01"),
        ("24", "2026-12-24"),
        ("24th", "2026-12-24"),
        ("5", "2027-01-05"),
    ])
    func readsDays(text: String, expected: String) {
        #expect(WhenParser.day(text, today: today)?.iso == expected)
    }

    @Test(arguments: ["", "someday", "feb 30", "13/40"])
    func refusesNonsenseDays(text: String) {
        #expect(WhenParser.day(text, today: today) == nil)
    }

    @Test(arguments: [
        ("6:40pm", 18 * 60 + 40),
        ("6:40 PM", 18 * 60 + 40),
        ("18:40", 18 * 60 + 40),
        ("6pm", 18 * 60),
        ("9a", 9 * 60),
        ("12am", 0),
        ("12pm", 12 * 60),
        ("noon", 12 * 60),
        ("midnight", 0),
        ("5", 17 * 60),
        ("9", 9 * 60),
        ("930", 9 * 60 + 30),
    ])
    func readsTimes(text: String, expected: Int) {
        #expect(WhenParser.minute(text) == expected)
    }

    @Test(arguments: ["", "25:00", "6:75", "later"])
    func refusesNonsenseTimes(text: String) {
        #expect(WhenParser.minute(text) == nil)
    }
}

@Suite("Habit stats")
struct HabitStatsTests {
    func logs(_ days: [String], value: Double = 1) -> [LocalDay: Double] {
        Dictionary(uniqueKeysWithValues: days.map { (d($0), value) })
    }

    @Test func dailyStreakIgnoresAnOpenToday() {
        let s = HabitStats.compute(rhythm: .daily, logs: logs(["2026-12-14", "2026-12-15", "2026-12-16"]), today: today)
        #expect(s.streak == 3)
        #expect(!s.isDoneToday)
        #expect(s.week.prefix(4).map { $0 ?? -1 } == [1, 1, 1, 0])
    }

    @Test func dailyStreakCountsTodayOnceDone() {
        let s = HabitStats.compute(rhythm: .daily, logs: logs(["2026-12-15", "2026-12-16", "2026-12-17"]), today: today)
        #expect(s.streak == 3)
        #expect(s.isDoneToday)
        #expect(s.progress == 1)
    }

    @Test func aMissedDayBreaksTheStreak() {
        let s = HabitStats.compute(rhythm: .daily, logs: logs(["2026-12-13", "2026-12-15", "2026-12-16"]), today: today)
        #expect(s.streak == 2)
    }

    @Test func daysThatArentScheduledDontBreakIt() {
        let rhythm = HabitRhythm.onDays([.monday, .wednesday])
        let s = HabitStats.compute(rhythm: rhythm, logs: logs(["2026-12-07", "2026-12-09", "2026-12-14", "2026-12-16"]), today: today)
        #expect(s.streak == 4)
        #expect(s.week[1] == nil)
    }

    @Test func amountHabitsUseTheirGoal() {
        let l: [LocalDay: Double] = [d("2026-12-16"): 15_200, d("2026-12-17"): 9_240]
        let s = HabitStats.compute(rhythm: .amountPerDay(15_000), logs: l, today: today)
        #expect(!s.isDoneToday)
        #expect(abs(s.progress - 0.616) < 0.001)
        #expect(s.streak == 1)
    }

    @Test func weeklyHabitsCountWeeks() {
        // 3 times a week: two full weeks before this one, 1 so far this week.
        let l = logs(["2026-11-30", "2026-12-02", "2026-12-04", "2026-12-07", "2026-12-09", "2026-12-11", "2026-12-15"])
        let s = HabitStats.compute(rhythm: .timesPerWeek(3), logs: l, today: today)
        #expect(s.countThisWeek == 1)
        #expect(s.streak == 2)
        #expect(s.streakUnit == .week)
        #expect(abs(s.progress - 1.0 / 3) < 0.001)
    }

    @Test func labels() {
        #expect(HabitRhythm.timesPerWeek(3).label(unit: nil) == "3 times a week")
        #expect(HabitRhythm.amountPerDay(15_000).label(unit: "steps") == "15,000 steps a day")
        #expect(HabitRhythm.onDays([.monday, .tuesday, .wednesday, .thursday, .friday]).label(unit: nil) == "weekdays")
    }
}

@Suite("Project progress")
struct ProjectProgressTests {
    @Test func nextStepFollowsMilestoneOrder() {
        let p = ProjectProgress.compute([
            ProgressTask(title: "loose task", isDone: false),
            ProgressTask(title: "pick a name", isDone: true, milestoneOrder: 0, order: 0),
            ProgressTask(title: "venue shortlist", isDone: false, milestoneOrder: 1, order: 1),
            ProgressTask(title: "visit three venues", isDone: false, milestoneOrder: 1, order: 0),
            ProgressTask(title: "dropped", isDone: false, milestoneOrder: 0, order: 1, isLetGo: true),
        ])
        #expect(p.done == 1)
        #expect(p.total == 4)
        #expect(p.percent == 25)
        #expect(p.nextStep == "visit three venues")
    }

    @Test func emptyProjectsAreZero() {
        let p = ProjectProgress.compute([])
        #expect(p.fraction == 0)
        #expect(p.nextStep == nil)
    }

    @Test func deadlinePace() {
        #expect(DeadlinePace.label(due: d("2026-12-20"), today: today) == "in 3 days")
        #expect(DeadlinePace.label(due: d("2027-01-12"), today: today) == "in 3 weeks")
        #expect(DeadlinePace.label(due: d("2026-12-15"), today: today) == "2 days late")
    }

    @Test func birthdaysRollToNextYear() {
        #expect(MonthDay(month: 1, day: 9).next(onOrAfter: today) == d("2027-01-09"))
        #expect(MonthDay(month: 12, day: 17).next(onOrAfter: today) == today)
        #expect(MonthDay(month: 2, day: 29).next(onOrAfter: today) == d("2027-02-28"))
    }
}
