import Foundation
import Testing
@testable import MiraCore

@Suite("Mira noticed")
struct NoticerTests {
    let today = LocalDay(iso: "2026-12-17")!   // a Thursday

    @Test func quietOnAnOrdinaryDay() {
        let input = Noticer.Input(today: today, habits: [.init(title: "spanish", streak: 12)])
        #expect(Noticer.pick(input) == nil)
    }

    @Test func roundStreaksAreNoticedWithTheirRealNumber() {
        let input = Noticer.Input(today: today, habits: [.init(title: "spanish", streak: 21), .init(title: "walk", streak: 7)])
        #expect(Noticer.pick(input)?.text == "Spanish: 21 days in a row.")
        #expect(Noticer.pick(input, off: [.streak]) == nil)
    }

    @Test func finishedComparesWithTheSameDayLastWeek() {
        let start = today.startOfWeek(.monday)          // Mon Dec 14
        var done: [LocalDay: Int] = [:]
        for i in 0...3 { done[start.adding(days: i)] = 2 }        // 8 this week by Thursday
        for i in 0...3 { done[start.adding(days: i - 7)] = 1 }    // 4 last week by Thursday
        done[start.adding(days: -2)] = 9                          // last Saturday doesn't count
        let n = Noticer.candidate(.finished, Noticer.Input(today: today, finished: done))
        #expect(n?.text == "You've finished 8 things this week, 4 more than by Thursday last week.")
        // Monday is too early to say anything.
        #expect(Noticer.candidate(.finished, Noticer.Input(today: start, finished: done)) == nil)
    }

    @Test func sleepAndMoodUseOnlyDaysWithBoth() {
        var sleep: [LocalDay: Double] = [:], mood: [LocalDay: Double] = [:]
        for i in 0..<3 { let d = today.adding(days: -i); sleep[d] = 6; mood[d] = 2 }
        for i in 3..<9 { let d = today.adding(days: -i); sleep[d] = 7.5; mood[d] = 4 }
        sleep[today.adding(days: -20)] = 3   // no mood that day: left out
        let n = Noticer.candidate(.sleepMood, Noticer.Input(today: today, sleep: sleep, mood: mood))
        #expect(n?.text == "On the 3 days you felt low, you'd slept 6 hours. On the others, 7.5.")
        // Too few low days says nothing.
        mood[today] = 4
        #expect(Noticer.candidate(.sleepMood, Noticer.Input(today: today, sleep: sleep, mood: mood)) == nil)
    }

    @Test func goalsMetOnMostDays() {
        let water = Noticer.GoalTracker(name: "water", goal: 8, lastDays: [8, 9, 3, 8, 8, 10, 2])
        #expect(Noticer.candidate(.goal, Noticer.Input(today: today, goals: [water]))?.text == "Water: goal met 5 of the last 7 days.")
        let less = Noticer.GoalTracker(name: "water", goal: 8, lastDays: [8, 1, 3, 8, 8, 1, 2])
        #expect(Noticer.candidate(.goal, Noticer.Input(today: today, goals: [less])) == nil)
    }

    @Test func oneLineAllDayAndItTurnsDayToDay() {
        let input = { (d: LocalDay) in Noticer.Input(today: d, habits: [.init(title: "spanish", streak: 21)],
            goals: [.init(name: "water", goal: 8, lastDays: [8, 8, 8, 8, 8, 8, 8])]) }
        #expect(Noticer.pick(input(today)) == Noticer.pick(input(today)))
        #expect(Noticer.pick(input(today)) != Noticer.pick(input(today.adding(days: 1))))
    }

    @Test func theNotificationKeepsQuietHoursAndCanBeOff() {
        let n = Noticing(kind: .streak, text: "Spanish: 21 days in a row.")
        let plan = { (s: NudgeSettings, now: Int) in
            NudgePlanner.plan(today: today, minuteNow: now, settings: s, timed: [], projects: [], anytime: [], noticed: n)
                .filter { $0.kind == .noticed } }
        #expect(plan(.standard, 9 * 60).map(\.body) == ["Spanish: 21 days in a row."])
        #expect(plan(.standard, 13 * 60).isEmpty)                 // already past 12:30
        var quiet = NudgeSettings.standard; quiet.quietStart = 12 * 60; quiet.quietEnd = 14 * 60
        #expect(plan(quiet, 9 * 60).isEmpty)
        var off = NudgeSettings.standard; off.enabled.remove(.noticed)
        #expect(plan(off, 9 * 60).isEmpty)
        // Older saved settings without the new fields still load.
        let old = #"{"enabled":["reminder"],"quietStart":1320,"quietEnd":420,"dailyMaximum":6,"reminderLead":10,"pacingMinute":540,"resurfacingMinute":900,"resurfaceAfterDays":14}"#
        let decoded = try? JSONDecoder().decode(NudgeSettings.self, from: Data(old.utf8))
        #expect(decoded?.noticedOffKinds == [])
    }
}
