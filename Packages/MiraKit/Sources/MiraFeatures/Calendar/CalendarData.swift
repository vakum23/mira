import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// One thing on a calendar day: a Mira item, a device calendar event, or a routine with a time.
enum CalendarThing: Identifiable {
    case item(DayItem)
    case event(CalendarEvent)
    case routine(Routine, LocalDay)

    var id: String {
        switch self {
        case .item(let i): return i.id
        case .event(let e): return "cal-\(e.id)"
        case .routine(let r, let d): return "routine-\(r.id)-\(d.iso)"
        }
    }

    var title: String {
        switch self {
        case .item(let i): return i.title
        case .event(let e): return e.title
        case .routine(let r, _): return r.title
        }
    }

    var startMinute: Int? {
        switch self {
        case .item(let i): return i.startMinute
        case .event(let e): return e.startMinute
        case .routine(let r, _): return r.timeMinute
        }
    }

    var durationMinutes: Int? {
        switch self {
        case .item(let i): return i.durationMinutes
        case .event(let e): return e.durationMinutes
        case .routine: return nil
        }
    }

    var isDone: Bool {
        if case .item(let i) = self { return i.isDone }
        return false
    }

    /// "9 AM", or "9 AM to 5 PM" for long blocks such as a work day.
    var timeLabel: String? {
        guard let start = startMinute else { return nil }
        if let d = durationMinutes, d >= TimelineRules.bandMinutes {
            return "\(Labels.time(minute: start)) to \(Labels.time(minute: (start + d) % (24 * 60)))"
        }
        return Labels.time(minute: start)
    }
}

/// Reads Mira items and visible device events for a range of days.
@MainActor
struct CalendarReader {
    let queries: Queries
    let source: CalendarSource?

    func events(from start: LocalDay, through end: LocalDay) -> [CalendarEvent] {
        // The source is Connections' VisibleCalendarSource, which already leaves switched-off
        // calendars out: one filter, not two (architect 11).
        source?.events(from: start, through: end) ?? []
    }
}

extension Color {
    /// A colour from "#RRGGBB", for device calendar colours.
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let v = UInt64(s, radix: 16) ?? 0x8A8A8A
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

/// A device calendar's event: the event form when it can be changed, else its details with why not.
struct EventSheet: View {
    let event: CalendarEvent
    let today: LocalDay
    var openDay: ((LocalDay) -> Void)? = nil
    @Environment(Connections.self) private var connections: Connections?
    @State private var read = Once()

    /// Read once: saving or deleting must not swap what's on screen while the sheet closes.
    @MainActor private final class Once {
        private var details: EventDetails??
        func details(_ event: CalendarEvent, _ source: CalendarSource?) -> EventDetails? {
            if let details { return details }
            let d = source?.details(of: event)
            details = .some(d)
            return d
        }
    }

    var body: some View {
        let details = read.details(event, connections?.calendar)
        if let details, details.readOnly == nil {
            EventForm(mode: .calendar(event, details), today: today, openDay: openDay)
        } else {
            EventDetailSheet(event: event, today: today, details: details, openDay: openDay)
        }
    }
}

/// An event Mira can't change, read-only, with the reason.
/// From Calendar it also opens the day, or a multi-day event's first day (UI 14). It grows with
/// the text and scrolls at the largest sizes, never clipping its own words (UI 9).
struct EventDetailSheet: View {
    let event: CalendarEvent
    let today: LocalDay
    var details: EventDetails?
    var openDay: ((LocalDay) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Circle().fill(Color(hex: event.colorHex)).frame(width: 10, height: 10)
                    Text(event.calendarTitle).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                }
                .padding(.trailing, 40)
                Text(event.title.emojiSpaced).font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(when).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
                    .fixedSize(horizontal: false, vertical: true)
                if let place = details?.draft.location, !place.isEmpty {
                    Text(place).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true)
                }
                if let notes = details?.draft.notes, !notes.isEmpty {
                    Text(notes).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true)
                }
                Text(details?.readOnly ?? "Mira can't find this event in your calendar any more.")
                    .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.faint)
                    .fixedSize(horizontal: false, vertical: true)
                if let openDay {
                    Button(event.extraDays > 0 ? "Open the first day" : "Open the day") { dismiss(); openDay(event.day) }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.small)
    }

    private var when: String {
        let day = Labels.day(event.day, today: today)
        guard let start = event.startMinute else { return event.extraDays > 0 ? "\(day), \(event.extraDays + 1) days" : "\(day), all day" }
        let end = start + (event.durationMinutes ?? 60)
        return "\(day), \(Labels.time(minute: start)) to \(Labels.time(minute: end % (24 * 60)))"
    }
}
