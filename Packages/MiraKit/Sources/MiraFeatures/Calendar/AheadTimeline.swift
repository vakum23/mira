import SwiftUI
import MiraCore
import MiraDomain
import MiraDesign
import MiraServices

/// Year › Ahead (prototype `timeline`): from today for about a year, deadlines, birthdays and
/// plans that run several days, by month, with how far off each is. Tap a row for its day.
/// On a phone the first eight show until "+N more".
struct AheadTimeline: View {
    let today: LocalDay
    let layout: CalLayout
    let reader: CalendarReader
    let openDay: (LocalDay) -> Void
    @Environment(MiraSession.self) private var session
    @State private var all = false

    var body: some View {
        let _ = session.revision
        let end = today.adding(days: Ahead.days)
        let spans = reader.events(from: today, through: end).filter { $0.extraDays > 0 }.map { e in
            AheadItem(id: "ev-\(e.id)", day: e.day, title: e.title, kind: .span,
                      detail: "multi-day · \(Labels.monthDay(e.day)) – \(Labels.monthDay(e.day.adding(days: e.extraDays)))")
        }
        let (months, more) = Ahead.months(session.queries.ahead(today: today) + spans, today: today,
                                          cap: layout == .phone && !all ? Ahead.phoneCap : nil)
        Card {
            HStack(spacing: 8) {
                Circle().fill(MiraTheme.accent).frame(width: 8, height: 8)
                Text("today · \(Labels.monthDay(today))").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
            }
            if months.isEmpty {
                Text("Nothing coming up yet.").font(MiraTheme.Fonts.hand(19)).foregroundStyle(MiraTheme.pencil)
            }
            ForEach(months) { m in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Labels.monthName(m.month)).font(MiraTheme.Fonts.serifItalic(20)).foregroundStyle(MiraTheme.ink)
                    if m.showsYear { Text(String(m.year)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint) }
                }
                .padding(.top, 8)
                ForEach(m.items) { item in row(item) }
            }
            if more > 0 {
                Button("+\(more) more") { withAnimation(MiraTheme.Motion.ease) { all = true } }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
        }
    }

    private func row(_ item: AheadItem) -> some View {
        let soon = today.days(until: item.day) <= 30
        return Button { openDay(item.day) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(item.day.day)").font(MiraTheme.Fonts.serif(19)).foregroundStyle(MiraTheme.ink)
                    Text(item.day.weekday.short).font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.faint)
                }
                .frame(width: 34, alignment: .leading)
                mark(item.kind).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                    Text(item.detail).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(Ahead.relative(item.day, today: today)).font(MiraTheme.Fonts.inter(12))
                    .foregroundStyle(soon ? MiraTheme.accentInk : MiraTheme.sub)
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.rule).frame(height: 1) }
    }

    @ViewBuilder private func mark(_ kind: AheadItem.Kind) -> some View {
        switch kind {
        case .hard: Circle().fill(MiraTheme.ink).frame(width: 10, height: 10)
        case .soft: Circle().strokeBorder(MiraTheme.sub, style: StrokeStyle(lineWidth: 1.4, dash: [2, 2])).frame(width: 10, height: 10)
        case .birthday: Circle().fill(MiraTheme.accent2).frame(width: 10, height: 10)
        case .span: Capsule().fill(MiraTheme.ink.opacity(0.15)).frame(width: 16, height: 8)
        case .event: Circle().strokeBorder(MiraTheme.ink, lineWidth: 1.4).frame(width: 10, height: 10)
        }
    }
}
