import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// Calendar: Day, Week, Month and Year, each with its own views. Mira items and the device's
/// calendar events show together; hidden calendars stay hidden everywhere.
public struct CalendarView: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var period: Period = .day
    @State private var anchor: LocalDay?
    @State private var dayStyle: DayStyle = .agenda
    @State private var weekStyle: WeekStyle = .spread
    @State private var monthStyle: MonthStyle = .grid
    @State private var yearStyle: YearStyle = .glance
    @State private var jumping = false
    @State private var editing: EditorTarget?
    @State private var showing: CalendarEvent?
    @AppStorage("mira.calendarConnectDismissed") private var connectDismissed = false

    enum Period: Hashable { case day, week, month, year }
    enum DayStyle: String, CaseIterable, Hashable { case agenda = "Agenda", blocks = "Blocks" }
    enum WeekStyle: String, CaseIterable, Hashable { case spread = "Spread", list = "List" }
    enum MonthStyle: String, CaseIterable, Hashable { case grid = "Grid", due = "Due" }
    enum YearStyle: String, CaseIterable, Hashable { case glance = "Glance", lists = "Lists" }

    public init() {}

    public var body: some View {
        let _ = session.revision
        let _ = connections?.revision
        let today = session.today
        let day = anchor ?? today
        let reader = CalendarReader(queries: session.queries, source: connections?.calendar)

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header(day: day, today: today)
                styleChips
                if let connections, !connections.calendar.hasAccess, !connectDismissed {
                    Card {
                        Text("See your calendar events here too.")
                            .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                        Text("Mira reads them from your calendars and never copies them.")
                            .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                        HStack(spacing: 8) {
                            Button("Connect calendars") { Task { await connections.connectCalendar() } }
                                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                            Button("Not now") { connectDismissed = true }
                                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                        }
                    }
                }
                switch period {
                case .day:
                    DayPage(day: day, today: today, style: dayStyle, reader: reader,
                            open: open, add: { add(on: day) })
                case .week:
                    WeekPage(start: day.startOfWeek(session.weekStart), today: today, style: weekStyle, reader: reader,
                             open: open, openDay: { anchor = $0; period = .day })
                case .month:
                    MonthPage(month: day.firstOfMonth, selected: day, today: today, style: monthStyle, reader: reader,
                              open: open, select: { anchor = $0 }, openDay: { anchor = $0; period = .day })
                case .year:
                    YearPage(year: day.year, today: today, style: yearStyle, reader: reader,
                             openMonth: { anchor = $0; period = .month }, openDay: { anchor = $0; period = .day })
                }
            }
            .padding(.horizontal, sizeClass == .compact ? 16 : 28)
            .padding(.vertical, 20)
        }
        .background(MiraTheme.paper)
        .sheet(isPresented: $jumping) {
            JumpSheet(day: day, today: today, weekStart: session.weekStart) { anchor = $0 }
        }
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(item: $showing) { EventSheet(event: $0, today: today) }
    }

    // MARK: Header

    private func header(day: LocalDay, today: LocalDay) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Button { jumping = true } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(title(day: day, today: today))
                            .font(MiraTheme.Fonts.display)
                            .foregroundStyle(MiraTheme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MiraTheme.sub)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityHint("Jump to a date")
                Spacer()
                if day != today {
                    ChipButton("Today") { anchor = nil }
                }
                arrow("chevron.left", label: "Previous") { step(-1, from: day) }
                arrow("chevron.right", label: "Next") { step(1, from: day) }
            }
            SectionTabs(selection: $period, tabs: [(.day, "Day"), (.week, "Week"), (.month, "Month"), (.year, "Year")])
        }
        .miraEntrance()
    }

    private func arrow(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(MiraTheme.ink)
                .frame(width: 36, height: 36)
                .background(MiraTheme.chip, in: Circle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private var styleChips: some View {
        HStack(spacing: 6) {
            switch period {
            case .day: chips(DayStyle.allCases, $dayStyle)
            case .week: chips(WeekStyle.allCases, $weekStyle)
            case .month: chips(MonthStyle.allCases, $monthStyle)
            case .year: chips(YearStyle.allCases, $yearStyle)
            }
        }
    }

    private func chips<S: RawRepresentable & Hashable>(_ all: [S], _ selection: Binding<S>) -> some View where S.RawValue == String {
        ForEach(all, id: \.self) { s in
            ChipButton(s.rawValue, isOn: selection.wrappedValue == s) {
                withAnimation(MiraTheme.Motion.spring) { selection.wrappedValue = s }
            }
        }
    }

    private func title(day: LocalDay, today: LocalDay) -> String {
        switch period {
        case .day:
            return Labels.day(day, today: today)
        case .week:
            let start = day.startOfWeek(session.weekStart)
            let end = start.adding(days: 6)
            if start.month == end.month { return "\(Labels.shortMonthName(start.month)) \(start.day) to \(end.day)" }
            return "\(Labels.shortMonthName(start.month)) \(start.day) to \(Labels.shortMonthName(end.month)) \(end.day)"
        case .month:
            return day.year == today.year ? Labels.monthName(day.month) : "\(Labels.monthName(day.month)) \(day.year)"
        case .year:
            return String(day.year)
        }
    }

    private func step(_ n: Int, from day: LocalDay) {
        withAnimation(MiraTheme.Motion.spring) {
            switch period {
            case .day: anchor = day.adding(days: n)
            case .week: anchor = day.adding(days: 7 * n)
            case .month: anchor = day.firstOfMonth.addingClamped(months: n)
            case .year: anchor = day.firstOfMonth.addingClamped(months: 12 * n)
            }
        }
    }

    // MARK: Actions

    private func open(_ thing: CalendarThing) {
        switch thing {
        case .item(let item): editing = EditorTarget(mode: .edit(item.entry, day: item.day))
        case .event(let e): showing = e
        }
    }

    private func add(on day: LocalDay) {
        editing = EditorTarget(mode: .new(EntryDraft(day: day)))
    }
}

/// Jump to any date: the shared month picker.
struct JumpSheet: View {
    let day: LocalDay
    let today: LocalDay
    let weekStart: Weekday
    let jump: (LocalDay) -> Void
    @State private var month: LocalDay
    @State private var picked: LocalDay?
    @Environment(\.dismiss) private var dismiss

    init(day: LocalDay, today: LocalDay, weekStart: Weekday, jump: @escaping (LocalDay) -> Void) {
        self.day = day
        self.today = today
        self.weekStart = weekStart
        self.jump = jump
        _month = State(initialValue: day.firstOfMonth)
        _picked = State(initialValue: day)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Go to").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
            MonthGrid(month: $month, selection: $picked, today: today, weekStart: weekStart)
            HStack {
                Button("Cancel") { dismiss() }
                    .buttonStyle(MiraButtonStyle(kind: .ghost))
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Go") {
                    if let picked { jump(picked) }
                    dismiss()
                }
                .buttonStyle(MiraButtonStyle(kind: .dark))
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .background(MiraTheme.paper)
        .presentationDetents([.medium])
    }
}
