import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// One thing on a calendar day: a Mira item or a device calendar event.
enum CalendarThing: Identifiable {
    case item(DayItem)
    case event(CalendarEvent)

    var id: String {
        switch self {
        case .item(let i): return i.id
        case .event(let e): return "ek-\(e.id)"
        }
    }

    var title: String {
        switch self {
        case .item(let i): return i.title
        case .event(let e): return e.title
        }
    }

    var startMinute: Int? {
        switch self {
        case .item(let i): return i.startMinute
        case .event(let e): return e.startMinute
        }
    }

    var durationMinutes: Int? {
        switch self {
        case .item(let i): return i.durationMinutes
        case .event(let e): return e.durationMinutes
        }
    }

    var isDone: Bool {
        if case .item(let i) = self { return i.isDone }
        return false
    }

    /// "9 AM", or "9 AM to 5 PM" for long blocks such as a work day.
    var timeLabel: String? {
        guard let start = startMinute else { return nil }
        if let d = durationMinutes, d >= 240 {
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

    func things(on day: LocalDay, events: [CalendarEvent]) -> [CalendarThing] {
        let items = queries.items(on: day).filter { $0.kind != .note && $0.status != .letGo }
        let evs = events.filter { $0.covers(day) }
        let all = items.map(CalendarThing.item) + evs.map(CalendarThing.event)
        return all.sorted { a, b in
            switch (a.startMinute, b.startMinute) {
            case let (x?, y?): return x < y
            case (nil, _?): return true
            case (_?, nil): return false
            default: return a.title.localizedStandardCompare(b.title) == .orderedAscending
            }
        }
    }

    func events(from start: LocalDay, through end: LocalDay) -> [CalendarEvent] {
        guard let source else { return [] }
        let hidden = queries.hiddenCalendarIDs()
        return source.events(from: start, through: end).filter { !hidden.contains($0.calendarID) }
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

/// One row on Day, Week and Month lists: check or calendar dot, title, time.
struct ThingRow: View {
    let thing: CalendarThing
    let toggle: (DayItem) -> Void
    let open: (CalendarThing) -> Void

    var body: some View {
        HStack(spacing: 10) {
            switch thing {
            case .item(let item):
                if item.kind == .task {
                    Check(isDone: item.isDone, size: 20, label: item.title) { toggle(item) }
                } else {
                    Circle().fill(MiraTheme.accent).frame(width: 8, height: 8).frame(width: 20)
                }
            case .event(let e):
                Circle().fill(Color(hex: e.colorHex)).frame(width: 8, height: 8).frame(width: 20)
            }
            Button { open(thing) } label: {
                HStack {
                    Text(thing.title)
                        .font(MiraTheme.Fonts.body)
                        .foregroundStyle(thing.isDone ? MiraTheme.sub : MiraTheme.ink)
                        .strikethrough(thing.isDone, color: MiraTheme.sub)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    if let t = thing.timeLabel {
                        Text(t).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(minHeight: 34)
    }
}

/// A device event's details. Events live in the Calendar app, so Mira shows them read-only.
struct EventSheet: View {
    let event: CalendarEvent
    let today: LocalDay
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle().fill(Color(hex: event.colorHex)).frame(width: 10, height: 10)
                Text(event.calendarTitle).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            }
            Text(event.title).font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            Text(when).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            Text("Edit this in the Calendar app.")
                .font(MiraTheme.Fonts.hand)
                .foregroundStyle(MiraTheme.pencil)
            Spacer()
            Button("Close") { dismiss() }
                .buttonStyle(MiraButtonStyle(kind: .ghost))
                .keyboardShortcut(.cancelAction)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.paper)
        .presentationDetents([.height(260)])
    }

    private var when: String {
        let day = Labels.day(event.day, today: today)
        guard let start = event.startMinute else { return event.extraDays > 0 ? "\(day), \(event.extraDays + 1) days" : "\(day), all day" }
        let end = start + (event.durationMinutes ?? 60)
        return "\(day), \(Labels.time(minute: start)) to \(Labels.time(minute: end % (24 * 60)))"
    }
}
