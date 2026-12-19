import Testing
import Foundation
@testable import MiraCore

/// "Start your day" and "Close out the day" (astrid, Dec 19).
@Suite struct RitualNudgeTests {
    let today = LocalDay(iso: "2026-12-17")!

    func plan(now: Int, settings: NudgeSettings = .standard, rituals: [DayRitual], name: String? = nil,
              awake: Int = 7 * 60, shown: Int = 0) -> [PlannedNudge] {
        NudgePlanner.plan(today: today, minuteNow: now, settings: settings, timed: [], projects: [], anytime: [],
                          alreadyShownToday: shown, rituals: rituals, name: name, awakeStart: awake)
    }

    @Test func startFiresAtTheStartOfAwakeHours() {
        let day = DayRitual(day: today, things: 4, firstTitle: "Venue tour", firstMinute: 14 * 60, done: 0, total: 3)
        let n = plan(now: 6 * 60, rituals: [day], name: "astrid", awake: 7 * 60 + 30).first { $0.kind == .startDay }
        #expect(n?.minute == 7 * 60 + 30)
        #expect(n?.title == "Good morning, astrid")
        #expect(n?.body == "4 things today. First up: Venue tour at 2 PM. What's your one line for today?")
    }

    @Test func startWordsWithNothingTimedOrNothingPlanned() {
        let untimed = DayRitual(day: today, things: 1)
        #expect(plan(now: 0, rituals: [untimed]).first { $0.kind == .startDay }?.body == "1 thing today. What's your one line for today?")
        let empty = DayRitual(day: today)
        let n = plan(now: 0, rituals: [empty]).first { $0.kind == .startDay }
        #expect(n?.title == "Good morning")
        #expect(n?.body == "Nothing planned yet. What's your one line for today?")
    }

    @Test func startSkipsAStartedDayAndAPassedTime() {
        #expect(plan(now: 0, rituals: [DayRitual(day: today, started: true)]).allSatisfy { $0.kind != .startDay })
        #expect(plan(now: 8 * 60, rituals: [DayRitual(day: today)]).allSatisfy { $0.kind != .startDay })
        // Tomorrow's still goes out.
        let next = plan(now: 8 * 60, rituals: [DayRitual(day: today), DayRitual(day: today.adding(days: 1))])
        #expect(next.contains { $0.kind == .startDay && $0.day == today.adding(days: 1) })
    }

    @Test func closeOutCountsWhatIsOpen() {
        let n = plan(now: 18 * 60, rituals: [DayRitual(day: today, started: true, done: 3, total: 5)]).first { $0.kind == .closeOut }
        #expect(n?.minute == 21 * 60)
        #expect(n?.title == "Close out the day")
        #expect(n?.body == "3 of 5 done. 2 still open can move to tomorrow.")
        #expect(n?.offersActions == true)
        let all = plan(now: 18 * 60, rituals: [DayRitual(day: today, done: 2, total: 2)]).first { $0.kind == .closeOut }
        #expect(all?.body == "All done. Nice.")
        #expect(all?.offersActions == false)
    }

    @Test func aClosedDayGetsNeither() {
        #expect(plan(now: 0, rituals: [DayRitual(day: today, closed: true, done: 1, total: 4)]).isEmpty)
    }

    @Test func quietHoursSkipRatherThanShift() {
        var s = NudgeSettings.standard
        s.closeOutMinute = 23 * 60       // inside 10 PM – 7 AM
        s.startDayMinute = 6 * 60
        #expect(plan(now: 0, settings: s, rituals: [DayRitual(day: today, total: 1)]).isEmpty)
    }

    @Test func overnightAwakeHoursStartLate() {
        // Up at 2 PM, asleep 4 AM to 2 PM.
        var s = NudgeSettings.standard
        (s.quietStart, s.quietEnd) = (4 * 60, 14 * 60)
        let n = plan(now: 9 * 60, settings: s, rituals: [DayRitual(day: today)], awake: 14 * 60)
        #expect(n.first { $0.kind == .startDay }?.minute == 14 * 60)
    }

    @Test func switchesAndQuietProactivityTurnThemOff() {
        var s = NudgeSettings.standard
        s.startDayOn = false
        s.closeOutOn = false
        #expect(plan(now: 0, settings: s, rituals: [DayRitual(day: today, total: 2)]).isEmpty)
        var quiet = NudgeSettings.standard
        quiet.remindersOnly = true
        #expect(plan(now: 0, settings: quiet, rituals: [DayRitual(day: today, total: 2)]).isEmpty)
    }

    @Test func notCountedInTheDailyMaximum() {
        let n = plan(now: 0, rituals: [DayRitual(day: today, total: 2)], shown: 99)
        #expect(n.map(\.kind) == [.startDay, .closeOut])
    }

    @Test func olderSettingsDecodeWithBothOn() throws {
        let old = #"{"enabled":["reminder","pacing"],"quietStart":1320,"quietEnd":420,"dailyMaximum":6,"reminderLead":10,"pacingMinute":540,"resurfacingMinute":900,"resurfaceAfterDays":14}"#
        let s = try JSONDecoder().decode(NudgeSettings.self, from: Data(old.utf8))
        #expect(s.startDayOn && s.closeOutOn)
        #expect(s.startDayMinute == nil && s.closeOutMinute == nil)
    }
}
