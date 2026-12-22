import Testing
@testable import MiraCore

@Suite struct EventDraftTests {
    let fri = LocalDay(iso: "2026-12-18")!
    func at(_ h: Int, _ m: Int = 0) -> Int { h * 60 + m }

    @Test func movingTheStartKeepsTheLength() {
        var d = EventDraft(startDay: fri, startMinute: at(10), minutes: 90)
        d.setStart(minute: at(14))
        #expect(d.endMinute == at(15, 30) && d.endDay == fri)
        d.setStart(minute: at(23))
        #expect(d.endDay == fri.adding(days: 1) && d.endMinute == at(0, 30), "past midnight")
        d.setStart(minute: at(9))
        #expect(d.endDay == fri && d.minutes == 90, "and back")
        d.setStart(day: fri.adding(days: 3))
        #expect(d.endDay == fri.adding(days: 3) && d.minutes == 90)
    }

    @Test("Today's + starts at the next free half hour")
    func nextFreeHalfHour() {
        #expect(EventDraft.nextFreeHalfHour(now: at(9, 10), busy: []) == at(9, 30))
        #expect(EventDraft.nextFreeHalfHour(now: at(9, 30), busy: []) == at(10), "on the half hour, the next one")
        #expect(EventDraft.nextFreeHalfHour(now: at(9, 10), busy: [at(9, 30)..<at(11)]) == at(11), "past a meeting")
        #expect(EventDraft.nextFreeHalfHour(now: at(9, 10), busy: [at(9, 45)..<at(10, 15)]) == at(10, 30), "a slot it only touches is taken")
        #expect(EventDraft.nextFreeHalfHour(now: at(9, 10), busy: [at(9)..<at(9, 30)]) == at(9, 30), "ending as it starts is free")
        #expect(EventDraft.nextFreeHalfHour(now: at(23, 40), busy: []) == at(23, 30), "late: the last half hour")
    }

    @Test func theEndIsNeverBeforeTheStart() {
        var d = EventDraft(startDay: fri, startMinute: at(10))
        d.setEnd(day: fri.adding(days: -2))
        #expect(d.endDay == fri && d.minutes == 60)
        d.setEnd(day: fri.adding(days: 1))
        d.setEnd(minute: at(8))
        #expect(d.minutes == 22 * 60)
        d.setEnd(day: fri)
        #expect(d.minutes == 60, "8 AM on the start day is before 10 AM, so an hour")
        d.setEnd(day: fri.adding(days: 2))
        d.setEnd(minute: at(9))
        #expect(d.endDay == fri.adding(days: 2), "an event over days keeps its last day")
    }

    @Test func anEndTimeBeforeTheStartIsTheNextMorning() {
        var d = EventDraft(startDay: fri, startMinute: at(23))
        d.setEnd(minute: at(1))
        #expect(d.endDay == fri.adding(days: 1) && d.minutes == 120)
        d.setEnd(minute: at(23, 30))
        #expect(d.endDay == fri && d.minutes == 30, "not a day and a half")
    }

    @Test func allDayAndBackKeepsTheTimes() {
        var d = EventDraft(startDay: fri, startMinute: at(23), minutes: 120, alert: 15)
        d.setAllDay(true)
        #expect(d.isAllDay && d.endDay == fri && d.alert == -540, "a late night is one day; the alert is that morning")
        d.setAllDay(false)
        #expect(d.minutes == 120 && d.endDay == fri.adding(days: 1) && d.alert == 0)
        var trip = EventDraft(allDay: fri, through: fri.adding(days: 3))
        trip.setStart(day: fri.adding(days: 7))
        #expect(trip.endDay == fri.adding(days: 10))
        trip.setEnd(day: fri)
        #expect(trip.endDay == trip.startDay)
    }

    @Test func aNewEventStartsAtTheSlotOrTheNextHour() {
        #expect(EventDraft.new(on: fri, at: 870, today: fri, now: 600).startMinute == 870)
        #expect(EventDraft.new(on: fri, today: fri, now: at(14, 20)).startMinute == at(15))
        #expect(EventDraft.new(on: fri, today: fri, now: at(23, 40)).startMinute == at(23), "still today")
        let other = EventDraft.new(on: fri.adding(days: 1), today: fri, now: at(14))
        #expect(other.startMinute == at(9) && other.minutes == 60)
        #expect(EventDraft.new(on: fri, at: at(23, 30), today: fri, now: 0).endDay == fri.adding(days: 1))
    }

    @Test func aWeeklyRepeatFollowsTheDay() {
        let old = EventDraft(startDay: fri, repeatRule: .weekly([.friday]))
        var d = old
        d.setStart(day: fri.adding(days: 3))
        #expect(d.repeatRule?.days == [.monday])
        #expect(!d.choseRepeat(from: old), "it only followed the start")
        d.repeatRule = .daily
        #expect(d.choseRepeat(from: old))
        var two = EventDraft(startDay: fri, repeatRule: .weekly([.monday, .friday]))
        two.setStart(day: fri.adding(days: 1))
        #expect(two.repeatRule?.days == [.monday, .friday], "several days are hers to change")
    }

    @Test func alertsReadPlainly() {
        #expect(EventAlert.choices(allDay: false, including: nil).map(\.label) == [
            "When it starts", "5 minutes before", "10 minutes before", "15 minutes before", "30 minutes before",
            "1 hour before", "2 hours before", "1 day before", "2 days before", "1 week before"])
        #expect(EventAlert.choices(allDay: true, including: nil).map(\.label) == [
            "On the day at 9 AM", "The day before at 9 AM", "2 days before at 9 AM", "A week before at 9 AM"])
        #expect(EventAlert.choices(allDay: false, including: 45).contains { $0.label == "45 minutes before" })
    }

    @Test func aTitleIsNeeded() {
        #expect(EventDraft(title: "  ", startDay: fri).validTitle == nil)
        #expect(EventDraft(title: " Dinner ", startDay: fri).validTitle == "Dinner")
    }
}
