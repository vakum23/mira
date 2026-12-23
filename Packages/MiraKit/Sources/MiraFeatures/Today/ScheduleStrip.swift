import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// What sits above the hours on Today's Schedule (build 13, 1.4): all-day and multi-day calendar
/// events, Mira events with no time, and deadlines due that day. Before, `entries()` read only the
/// timed blocks, so a wedding all day left the card saying "Nothing planned".
struct StripItem: Identifiable {
    enum Target { case event(CalendarEvent), item(DayItem), project(UUID) }
    let id: String
    let title: String
    /// "all day", "day 2 of 5", "due", "due · must be done".
    let detail: String
    let target: Target

    @MainActor
    static func items(_ timeline: DayTimeline, deadlines: [Deadline], day: LocalDay) -> [StripItem] {
        var out: [StripItem] = []
        for e in timeline.spans {
            let first = e.day, last = e.day.adding(days: e.extraDays)
            out.append(StripItem(id: "span-\(e.id)", title: e.title.emojiSpaced,
                                 detail: "day \(first.days(until: day) + 1) of \(first.days(until: last) + 1)", target: .event(e)))
        }
        for e in timeline.allDay {
            out.append(StripItem(id: "allday-\(e.id)", title: e.title.emojiSpaced, detail: "all day", target: .event(e)))
        }
        for l in timeline.untimed where l.kind == .event {
            guard let item = l.item else { continue }
            out.append(StripItem(id: "untimed-\(l.id)", title: l.title, detail: "no set time", target: .item(item)))
        }
        for d in deadlines where d.day == day {
            let title = d.milestone != nil ? "\(d.project.title): \(d.title)" : d.title
            out.append(StripItem(id: "due-\(d.id)", title: title.emojiSpaced,
                                 detail: d.kind == .hard && d.milestone == nil ? "due · must be done" : "due", target: .project(d.project.id)))
        }
        return out
    }

    /// Two lines at most; the rest are said as "+N more".
    static let inSight = 2
}

/// The strip: up to two rows, each a tap that opens its thing, then "+N more" listing the rest.
struct ScheduleStripView: View {
    let items: [StripItem]
    let open: (StripItem) -> Void

    var body: some View {
        let shown = Array(items.prefix(StripItem.inSight))
        let rest = Array(items.dropFirst(StripItem.inSight))
        VStack(alignment: .leading, spacing: 4) {
            ForEach(shown) { s in
                Button { open(s) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        EmojiTitle(s.title).font(MiraTheme.Fonts.serif(14.5)).foregroundStyle(MiraTheme.ink)
                            .lineLimit(2).multilineTextAlignment(.leading)
                        Text(s.detail).font(MiraTheme.Fonts.serifItalic(12.5)).foregroundStyle(MiraTheme.sub).fixedSize()
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .frame(maxWidth: .infinity, minHeight: HitSize.full, alignment: .leading)
                    .background(MiraTheme.accentSoft.opacity(0.55), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(s.title), \(s.detail)")
            }
            if !rest.isEmpty {
                Menu {
                    ForEach(rest) { s in Button("\(s.title) · \(s.detail)") { open(s) } }
                } label: {
                    Text("+\(rest.count) more").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                        .hitArea()
                }
                .menuStyle(.button).buttonStyle(.plain).fixedSize()
                .accessibilityLabel("\(rest.count) more today: \(rest.map(\.title).joined(separator: ", "))")
            }
        }
        .padding(.top, 6)
        .accessibilityIdentifier("schedule.strip")
    }
}
