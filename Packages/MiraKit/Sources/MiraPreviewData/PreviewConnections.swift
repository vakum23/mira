import Foundation
import MiraCore
import MiraServices

extension PreviewWorld {
    /// Fixed calendars, events and Health readings for Dec 17, so previews show the
    /// device side of Calendar and the Health trackers without asking for access.
    @MainActor
    public static func connections() -> Connections {
        let home = DeviceCalendar(id: "home", title: "Home", colorHex: "#5E97E0", allowsWrites: true)
        let work = DeviceCalendar(id: "work", title: "Work", colorHex: "#E06A9B", allowsWrites: true)
        let birthdays = DeviceCalendar(id: "birthdays", title: "Birthdays", colorHex: "#8776C9", allowsWrites: false)
        let d = today
        let events = [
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
        return Connections.fixed(events: events, calendars: [home, work, birthdays],
                                 health: [.steps: 9_240, .sleepMinutes: 7 * 60 + 12, .mindfulMinutes: 12],
                                 sky: SkyReading(temperature: 57, summary: "Clear and bright", symbol: .sun,
                                                 sunrise: 7 * 60 + 19, sunset: 16 * 60 + 53))
    }
}
