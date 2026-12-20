import Foundation
import MiraCore
import MiraServices

extension PreviewWorld {
    /// Fixed calendars, events and Health readings for Dec 17, so previews show the
    /// device side of Calendar and the Health trackers without asking for access.
    @MainActor
    public static func connections() -> Connections {
        let home = DeviceCalendar(id: "home", title: "Home", colorHex: "#5E97E0", allowsWrites: true, account: "iCloud")
        let work = DeviceCalendar(id: "work", title: "Work", colorHex: "#E06A9B", allowsWrites: true, account: "Gmail")
        let birthdays = DeviceCalendar(id: "birthdays", title: "Birthdays", colorHex: "#8776C9", allowsWrites: false, account: "Other")
        let d = today
        var events = [
            CalendarEvent(id: "e1", title: "Dentist", day: d.adding(days: 1), startMinute: 10 * 60 + 30, durationMinutes: 45,
                          calendarID: home.id, calendarTitle: home.title, colorHex: home.colorHex),
            CalendarEvent(id: "e2", title: "Quarterly planning", day: d.adding(days: 4), startMinute: 13 * 60, durationMinutes: 120,
                          calendarID: work.id, calendarTitle: work.title, colorHex: work.colorHex),
            CalendarEvent(id: "e3", title: "Mum's birthday", day: d.adding(days: 6), startMinute: nil, durationMinutes: nil,
                          calendarID: birthdays.id, calendarTitle: birthdays.title, colorHex: birthdays.colorHex),
            // One work event on the sample day itself, so switching Work off shows on Today.
            CalendarEvent(id: "e5", title: "Team trivia", day: d, startMinute: 21 * 60, durationMinutes: 60,
                          calendarID: work.id, calendarTitle: work.title, colorHex: work.colorHex),
            CalendarEvent(id: "e4", title: "Winter break", day: d.adding(days: 7), startMinute: nil, durationMinutes: nil,
                          calendarID: home.id, calendarTitle: home.title, colorHex: home.colorHex, extraDays: 4),
        ]
        // -MiraScheduleStress YES: the hard cases for Today's event blocks (Dec 19): three that
        // overlap, a 15-minute one, a long title, an all-day one and one past midnight.
        if UserDefaults.standard.bool(forKey: "MiraScheduleStress") {
            func ev(_ id: String, _ t: String, _ start: Int?, _ len: Int?, _ c: DeviceCalendar) -> CalendarEvent {
                CalendarEvent(id: id, title: t, day: d, startMinute: start, durationMinutes: len,
                              calendarID: c.id, calendarTitle: c.title, colorHex: c.colorHex)
            }
            events += [
                ev("s1", "Budget review", 11 * 60, 60, work), ev("s2", "Call the landlord", 11 * 60 + 15, 30, home),
                ev("s3", "Pick up the dry cleaning", 11 * 60 + 30, 45, home),
                ev("s4", "Quick check-in", 9 * 60, 15, work),
                ev("s5", "Quarterly planning with the whole design team and the new hires from the spring cohort", 12 * 60 + 50, 70, work),
                ev("s6", "Holiday market", nil, nil, home),
                ev("s7", "Late flight home", 22 * 60 + 30, 150, home),
                // A two-hour block over two-digit hours (astrid's iPhone, Dec 19).
                ev("s8", "Studio time", 9 * 60 + 30, 120, home),
            ]
        }
        return Connections.fixed(events: events, calendars: [home, work, birthdays],
                                 health: [.steps: 9_240, .sleepMinutes: 7 * 60 + 12, .mindfulMinutes: 12],
                                 sky: SkyReading(temperature: 57, summary: "Clear and bright", symbol: .sun,
                                                 sunrise: 7 * 60 + 19, sunset: 16 * 60 + 53),
                                 // -MiraCalendarNotAsked YES: Calendar access isn't granted until the welcome asks.
                                 calendarGranted: !UserDefaults.standard.bool(forKey: "MiraCalendarNotAsked"))
    }
}
