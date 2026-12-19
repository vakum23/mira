import Testing
@testable import MiraCore

@Suite("Nudge planner")
struct NudgePlannerTests {
    let today = LocalDay(iso: "2026-12-17")!
    let settings = NudgeSettings.standard

    func plan(now: Int = 14 * 60 + 20, settings: NudgeSettings? = nil, timed: [TimedItem] = [],
              projects: [PacedProject] = [], anytime: [ResurfaceCandidate] = [], shown: Int = 0) -> [PlannedNudge] {
        NudgePlanner.plan(today: today, minuteNow: now, settings: settings ?? self.settings,
                          timed: timed, projects: projects, anytime: anytime, alreadyShownToday: shown)
    }

    @Test func remindsBeforeTimedItemsStillAhead() {
        let n = plan(timed: [
            TimedItem(id: "a", title: "Design review", day: today, startMinute: 16 * 60),
            TimedItem(id: "b", title: "Stand-up", day: today, startMinute: 9 * 60),
            TimedItem(id: "c", title: "Gym", day: today, startMinute: 18 * 60, isDone: true),
        ])
        #expect(n.map(\.subjectID) == ["a"])
        #expect(n[0].minute == 15 * 60 + 50)
        #expect(n[0].body == "At 4 PM")
        #expect(n[0].offersActions)
    }

    @Test func eventsGetNoActionsAndQuietHoursDropReminders() {
        let n = plan(timed: [
            TimedItem(id: "e", title: "Dinner", day: today, startMinute: 19 * 60, isEvent: true),
            TimedItem(id: "q", title: "Late call", day: today, startMinute: 23 * 60),
        ])
        #expect(n.map(\.subjectID) == ["e"])
        #expect(n[0].offersActions == false)
    }

    @Test func planningAgainGivesTheSameIDs() {
        let item = TimedItem(id: "a", title: "Walk", day: today.adding(days: 1), startMinute: 8 * 60)
        #expect(plan(timed: [item]).map(\.id) == plan(timed: [item]).map(\.id))
    }

    @Test func pacingPicksTheProjectFurthestBehind() {
        let start = today.adding(days: -20)
        let n = plan(projects: [
            PacedProject(id: "ok", title: "Zine", startDay: start, due: today.adding(days: 20), done: 5, total: 10),
            PacedProject(id: "late", title: "Social club", startDay: start, due: today.adding(days: 10), done: 1, total: 10,
                         nextStep: "Book the room"),
        ])
        #expect(n.count == 1)
        #expect(n[0].subjectID == "late")
        #expect(n[0].day == today.adding(days: 1))
        #expect(n[0].minute == 9 * 60)
        #expect(n[0].body == "Due in 10 days. Next: Book the room")
    }

    @Test func resurfacesTheOldestAnytimeItemOnce() {
        let n = plan(anytime: [
            ResurfaceCandidate(id: "new", title: "Frame print", lastTouched: today.adding(days: -3)),
            ResurfaceCandidate(id: "old", title: "Learn the ukulele", lastTouched: today.adding(days: -30)),
            ResurfaceCandidate(id: "older", title: "Sort photos", lastTouched: today.adding(days: -21)),
        ])
        #expect(n.map(\.subjectID) == ["old"])
        #expect(n[0].day == today)
        #expect(n[0].minute == 15 * 60)
    }

    /// Settings › AI › Quiet is "Reminders only", so the old Anytime thing doesn't come back up.
    @Test func quietSendsRemindersOnly() {
        var s = settings
        s.remindersOnly = true
        let n = plan(settings: s, timed: [TimedItem(id: "t", title: "Bible study", day: today, startMinute: 18 * 60 + 15)],
                     anytime: [ResurfaceCandidate(id: "old", title: "Learn the ukulele", lastTouched: today.adding(days: -30))])
        #expect(n.map(\.subjectID) == ["t"])
    }

    @Test func dailyMaximumCountsWhatWasAlreadyShownAndKeepsRemindersFirst() {
        var s = settings
        s.dailyMaximum = 2
        let n = plan(settings: s,
                     timed: [TimedItem(id: "a", title: "A", day: today, startMinute: 17 * 60),
                             TimedItem(id: "b", title: "B", day: today, startMinute: 18 * 60)],
                     anytime: [ResurfaceCandidate(id: "old", title: "Old", lastTouched: today.adding(days: -30))],
                     shown: 1)
        #expect(n.map(\.subjectID) == ["a"])
    }

    @Test func kindsCanBeTurnedOff() {
        var s = settings
        s.enabled = [.pacing]
        let n = plan(settings: s, timed: [TimedItem(id: "a", title: "A", day: today, startMinute: 17 * 60)])
        #expect(n.isEmpty)
    }

    @Test func overnightQuietHours() {
        #expect(settings.isQuiet(23 * 60))
        #expect(settings.isQuiet(6 * 60 + 59))
        #expect(!settings.isQuiet(7 * 60))
        #expect(!settings.isQuiet(21 * 60 + 59))
    }

    @Test func lagIsZeroWhenAhead() {
        let p = PacedProject(id: "p", title: "P", startDay: today.adding(days: -10), due: today.adding(days: 10), done: 8, total: 10)
        #expect(p.lag(today: today) == 0)
    }
}
