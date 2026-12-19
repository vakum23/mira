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
    @State private var weekStyle: WeekStyle = .blocks
    @State private var monthStyle: MonthStyle = .grid
    @State private var yearStyle: YearStyle = .glance
    @State private var jumping = false
    @State private var calendars = false
    @State private var editing: EditorTarget?
    @State private var showing: CalendarEvent?
    @State private var width: CGFloat = 1000
    @AppStorage("mira.calendarConnectDismissed") private var connectDismissed = false

    enum Period: Hashable { case day, week, month, year }
    enum DayStyle: String, CaseIterable, Hashable { case agenda = "Agenda", blocks = "Blocks", journal = "Journal" }
    enum WeekStyle: String, CaseIterable, Hashable { case spread = "Spread", blocks = "Blocks", list = "List" }
    enum MonthStyle: String, CaseIterable, Hashable { case spread = "Spread", grid = "Grid", due = "Due" }
    enum YearStyle: String, CaseIterable, Hashable { case glance = "Glance", lists = "Lists", ahead = "Ahead" }

    public init() {
        // Debug launch flags, for screenshots: -MiraCalPeriod week -MiraCalStyle Blocks
        let d = UserDefaults.standard
        switch d.string(forKey: "MiraCalPeriod") {
        case "week": _period = State(initialValue: .week)
        case "month": _period = State(initialValue: .month)
        case "year": _period = State(initialValue: .year)
        default: break
        }
        if let st = d.string(forKey: "MiraCalStyle") {
            if let v = DayStyle(rawValue: st) { _dayStyle = State(initialValue: v) }
            if let v = WeekStyle(rawValue: st) { _weekStyle = State(initialValue: v) }
            if let v = MonthStyle(rawValue: st) { _monthStyle = State(initialValue: v) }
            if let v = YearStyle(rawValue: st) { _yearStyle = State(initialValue: v) }
        }
    }

    private var layout: CalLayout {
        #if os(macOS)
        return .mac
        #else
        if sizeClass == .compact { return .phone }
        return width >= 880 ? .padL : .padP
        #endif
    }

    public var body: some View {
        let _ = session.revision
        let _ = connections?.revision
        let today = session.today
        let day = anchor ?? today
        let reader = CalendarReader(queries: session.queries, source: connections?.calendar)
        let phone = layout == .phone

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(day: day, today: today)
                    // "Plan tomorrow" and "Fri ›" on Today open the day itself.
                    .onChange(of: session.opening, initial: true) { _, o in
                        switch o {
                        case .day(let d)?: session.opening = nil; period = .day; anchor = d
                        // Search's "Jump to › This week".
                        case .week(let d)?: session.opening = nil; period = .week; anchor = d
                        default: return
                        }
                    }
                if let connections, !connections.calendar.hasAccess, !connectDismissed {
                    Card {
                        Text("See your calendar events here too.")
                            .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                        Text("Mira reads them from your calendars and never copies them.")
                            .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                        HStack(spacing: 8) {
                            ConnectCalendarButton()
                            Button("Not now") { connectDismissed = true }
                                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                        }
                    }
                    .padding(.bottom, 16)
                }
                Group {
                    switch period {
                    case .day:
                        // A day with no page has no Journal view; show its agenda instead.
                        DayPage(day: day, today: today,
                                style: dayStyle == .journal && session.queries.page(on: day) == nil ? .agenda : dayStyle, layout: layout, reader: reader,
                                open: open, add: { add(on: day) }, openDay: { go($0, .day) })
                    case .week:
                        WeekPage(start: day.startOfWeek(session.weekStart), today: today, style: weekStyle, layout: layout, reader: reader,
                                 open: open, openDay: { go($0, .day) })
                    case .month:
                        MonthPage(month: day.firstOfMonth, selected: day, today: today, style: monthStyle, layout: layout, reader: reader,
                                  open: open, select: { anchor = $0 }, openDay: { go($0, .day) }, add: { add(on: $0) })
                    case .year:
                        YearPage(year: day.year, today: today, style: yearStyle, layout: layout, reader: reader,
                                 openMonth: { go($0, .month) }, openDay: { go($0, .day) })
                    }
                }
                .id("\(period)-\(day.iso)")
                .transition(.opacity.combined(with: .offset(y: 6)))
            }
            .padding(.horizontal, phone ? 16 : 28)
            .padding(.top, phone ? 12 : 22)
            .padding(.bottom, 28)
        }
        .overlay(alignment: .bottom) {
            if period == .week && weekStyle != .spread {
                WeekTray(open: open).padding(.horizontal, layout == .phone ? 12 : 36).padding(.bottom, 12)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(MiraTheme.paper)
        .sensoryFeedback(.selection, trigger: period)
        .sensoryFeedback(.selection, trigger: day)
        .sheet(isPresented: $jumping) {
            JumpSheet(day: day, today: today, weekStart: session.weekStart) { anchor = $0 }
        }
        .sheet(isPresented: $calendars) { CalendarsSheet() }
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(item: $showing) { EventSheet(event: $0, today: today) }
    }

    private func go(_ d: LocalDay, _ p: Period) {
        withAnimation(MiraTheme.Motion.spring) { anchor = d; period = p }
    }

    // MARK: Header

    @ViewBuilder
    private func header(day: LocalDay, today: LocalDay) -> some View {
        let scales: [(Period, String)] = [(.day, "Day"), (.week, "Week"), (.month, "Month"), (.year, "Year")]
        let phone = layout == .phone
        let n = neighbours(day: day, today: today)
        let common = { (views: AnyView) in views }
        let _ = common
        switch period {
        case .day:
            let journal = session.queries.page(on: day) != nil
            CalHeader(scale: scaleBinding, scales: scales, view: $dayStyle,
                      views: DayStyle.allCases.filter { $0 != .journal || journal }.map { ($0, $0.rawValue) },
                      kicker: n.kicker, isNow: n.isNow, title: n.title, prev: n.prev, next: n.next, phone: phone,
                      goPrev: { step(-1, from: day) }, goNext: { step(1, from: day) }, goToday: { withAnimation(MiraTheme.Motion.spring) { anchor = nil } },
                      jump: { jumping = true }, settings: { calendars = true })
        case .week:
            CalHeader(scale: scaleBinding, scales: scales, view: $weekStyle, views: WeekStyle.allCases.map { ($0, $0.rawValue) },
                      kicker: n.kicker, isNow: n.isNow, title: n.title, prev: n.prev, next: n.next, phone: phone,
                      goPrev: { step(-1, from: day) }, goNext: { step(1, from: day) }, goToday: { withAnimation(MiraTheme.Motion.spring) { anchor = nil } },
                      jump: { jumping = true }, settings: { calendars = true })
        case .month:
            CalHeader(scale: scaleBinding, scales: scales, view: $monthStyle, views: MonthStyle.allCases.map { ($0, $0.rawValue) },
                      kicker: n.kicker, isNow: n.isNow, title: n.title, prev: n.prev, next: n.next, phone: phone,
                      goPrev: { step(-1, from: day) }, goNext: { step(1, from: day) }, goToday: { withAnimation(MiraTheme.Motion.spring) { anchor = nil } },
                      jump: { jumping = true }, settings: { calendars = true })
        case .year:
            CalHeader(scale: scaleBinding, scales: scales, view: $yearStyle, views: YearStyle.allCases.map { ($0, $0.rawValue) },
                      kicker: n.kicker, isNow: n.isNow, title: n.title, prev: n.prev, next: n.next, phone: phone,
                      goPrev: { step(-1, from: day) }, goNext: { step(1, from: day) }, goToday: { withAnimation(MiraTheme.Motion.spring) { anchor = nil } },
                      jump: { jumping = true }, settings: { calendars = true })
        }
    }

    private var scaleBinding: Binding<Period> {
        Binding(get: { period }, set: { p in withAnimation(MiraTheme.Motion.spring) { period = p } })
    }

    private func weekLabel(_ start: LocalDay) -> String {
        let end = start.adding(days: 6)
        if start.month == end.month { return "\(Labels.shortMonthName(start.month)) \(start.day)–\(end.day)" }
        return "\(Labels.shortMonthName(start.month)) \(start.day) – \(Labels.shortMonthName(end.month)) \(end.day)"
    }

    private func neighbours(day: LocalDay, today: LocalDay) -> (kicker: String, isNow: Bool, title: String, prev: String, next: String) {
        let phone = layout == .phone
        switch period {
        case .day:
            let isNow = day == today
            return (isNow ? "today" : relativeWords(day, today: today), isNow, phone ? day.shortLabel : day.longLabel,
                    day.adding(days: -1).shortLabel, day.adding(days: 1).shortLabel)
        case .week:
            let s = day.startOfWeek(session.weekStart)
            let isNow = (0..<7).contains(s.days(until: today))
            let kicker = isNow ? "this week" : today < s ? relativeWords(s, today: today).replacingOccurrences(of: "in ", with: "starts in ") : "past week"
            let end = s.adding(days: 6)
            return (kicker, isNow, weekLabel(s) + (end.year != today.year ? ", \(end.year)" : ""),
                    weekLabel(s.adding(days: -7)), weekLabel(s.adding(days: 7)))
        case .month:
            let m = day.firstOfMonth
            let isNow = m.month == today.month && m.year == today.year
            let name = { (d: LocalDay) in (phone ? Labels.shortMonthName(d.month) : Labels.monthName(d.month)) + (d.year != m.year && !phone ? " \(d.year)" : "") }
            return (isNow ? "this month · \(m.year)" : String(m.year), isNow,
                    Labels.monthName(m.month) + (m.year != today.year ? " \(m.year)" : ""),
                    name(m.addingClamped(months: -1)), name(m.addingClamped(months: 1)))
        case .year:
            let isNow = day.year == today.year
            let kicker = isNow ? "this year" : day.year == today.year + 1 ? "starts in \(today.days(until: LocalDay(year: day.year, month: 1, day: 1)!)) days" : ""
            return (kicker, isNow, String(day.year), String(day.year - 1), String(day.year + 1))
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
