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
    @Environment(\.miraLayout) private var miraLayout
    /// The scale, the date and each scale's view, kept while she is elsewhere (UI 4).
    @SceneStorage("mira.calendar.memory") private var memoryRaw = ""
    @State private var sheet: CalSheet?
    @State private var editing: EditorTarget?
    @State private var showing: CalendarEvent?
    @State private var routine: RoutineOnDay?
    /// The floating Anytime tray's height, so the page's + sits above it.
    @State private var trayHeight: CGFloat = 0
    @AppStorage("mira.calendarConnectDismissed") private var connectDismissed = false
    #if os(macOS)
    @FocusState private var keys: Bool
    #endif

    enum Period: String, Hashable { case day, week, month, year }
    enum DayStyle: String, CaseIterable, Hashable { case agenda = "Agenda", blocks = "Blocks", journal = "Journal", todo = "To do", habits = "Habits" }
    enum WeekStyle: String, CaseIterable, Hashable { case list = "List", blocks = "Blocks", spread = "Spread", habits = "Habits", projects = "Projects" }
    enum MonthStyle: String, CaseIterable, Hashable { case grid = "Grid", due = "Due", spread = "Spread", habits = "Habits", projects = "Projects" }
    // Lists moved to Library › Collections (build 13); a Year view saved as "Lists" reads as Glance.
    enum YearStyle: String, CaseIterable, Hashable { case glance = "Glance", ahead = "Ahead" }

    public init() {}

    /// The shared rule (`MiraLayout`, from RootView), the same one Today and Ask read.
    private var layout: CalLayout {
        switch miraLayout {
        case .mac: return .mac
        case .padL: return .padL
        case .padP: return .padP
        case .phone: return .phone
        }
    }
    private var phone: Bool { layout == .phone }

    // MARK: What she was looking at

    /// The views she picked (Agenda or Blocks…) outlast the window: closing Mira keeps them.
    @AppStorage("calendar.views") private var viewsRaw = ""
    private var memory: CalendarMemory {
        var m = CalendarMemory(raw: memoryRaw)
        m.views = CalendarMemory(raw: viewsRaw).views
        return m
    }
    private func remember(_ change: (inout CalendarMemory) -> Void) {
        var m = memory
        change(&m)
        memoryRaw = m.raw
        var kept = CalendarMemory()
        kept.views = m.views
        viewsRaw = kept.raw
    }
    private var period: Period { Period(rawValue: memory.scale) ?? .day }

    /// The views each scale offers: the prototype's VIEWS on iPad and Mac, PVIEWS on iPhone
    /// (designer 3), where Day adds To do (or Done) and Habits on other days.
    private func dayViews(_ day: LocalDay, today: LocalDay) -> [DayStyle] {
        var v: [DayStyle] = [.agenda, .blocks]
        if session.queries.page(on: day) != nil { v.append(.journal) }
        if phone && day != today { v += [.habits, .todo] }
        return v
    }
    // Day and Week name and order their views alike: Agenda, Blocks, Pages, Habits… (UX review P12).
    private var weekViews: [WeekStyle] { phone ? [.list, .blocks, .spread, .habits, .projects] : [.list, .blocks, .spread] }
    private var monthViews: [MonthStyle] { phone ? [.grid, .due, .spread, .habits, .projects] : [.spread, .grid, .due] }

    private func dayStyle(_ day: LocalDay, today: LocalDay) -> DayStyle {
        DayStyle(rawValue: memory.view("day", phone: phone, offered: dayViews(day, today: today).map(\.rawValue))) ?? .agenda
    }
    private var weekStyle: WeekStyle { WeekStyle(rawValue: memory.view("week", phone: phone, offered: weekViews.map(\.rawValue))) ?? .list }
    private var monthStyle: MonthStyle { MonthStyle(rawValue: memory.view("month", phone: phone, offered: monthViews.map(\.rawValue))) ?? .grid }
    private var yearStyle: YearStyle { YearStyle(rawValue: memory.view("year", phone: phone)) ?? .glance }

    private func setView(_ view: String) {
        withAnimation(MiraTheme.Motion.spring) { remember { $0.setView(view, for: period.rawValue, phone: phone) } }
    }

    private func setAnchor(_ d: LocalDay?) { remember { $0.setAnchor(d, today: session.today) } }

    public var body: some View {
        let _ = session.revision
        let _ = connections?.revision
        let today = session.today
        let day = memory.anchor(today: today) ?? today
        let reader = CalendarReader(queries: session.queries, source: connections?.calendar)
        let floatingTray = period == .week && weekStyle != .spread && (layout == .padL || layout == .mac)

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(day: day, today: today)
                    // "Plan tomorrow" and "Fri ›" on Today open the day itself.
                    .onChange(of: session.opening, initial: true) { _, o in
                        switch o {
                        case .day(let d)?: session.opening = nil; go(d, .day)
                        // Search's "Jump to › This week".
                        case .week(let d)?: session.opening = nil; go(d, .week)
                        default: return
                        }
                    }
                if let connections, !connections.calendar.hasAccess, !connectDismissed {
                    // One slim line with its two buttons beside it, not a card over the top of
                    // every view (build 14, 5.48). Where they don't fit beside it, under it.
                    CalendarConnectLine { connectDismissed = true }
                        .padding(.bottom, 12)
                }
                if period == .week && phone {
                    // iPhone: a small pill under the header, not a tray over the word bar (designer 11).
                    TrayPill { sheet = .tray }.padding(.bottom, 14)
                }
                Group {
                    switch period {
                    case .day:
                        DayPage(day: day, today: today, style: dayStyle(day, today: today), layout: layout, reader: reader,
                                open: open, openDay: { go($0, .day) },
                                showJournal: { remember { $0.setView(DayStyle.journal.rawValue, for: "day", phone: phone) } })
                    case .week:
                        WeekPage(start: day.startOfWeek(session.weekStart), today: today, style: weekStyle, layout: layout, reader: reader,
                                 trayInline: layout == .padP, floatingTray: floatingTray, open: open, openDay: { go($0, .day) },
                                 startReset: { sheet = .reset })
                    case .month:
                        MonthPage(month: day.firstOfMonth, selected: day, today: today, style: monthStyle, layout: layout, reader: reader,
                                  open: open, select: { setAnchor($0) }, openDay: { go($0, .day) })
                    case .year:
                        YearPage(year: day.year, today: today, style: yearStyle, layout: layout, reader: reader,
                                 openMonth: { go($0, .month) }, openDay: { go($0, .day) })
                    }
                }
                // One page at a time: another view, day or scale swaps at once, never two lists faded
                // over each other (Design/process/adaptive-layout.md, 7).
                .id("\(period)-\(views(day: day, today: today).current)-\(day.iso)")
                .transition(.identity)
            }
            .miraPagePadding(miraLayout, top: phone ? 12 : 22, bottom: 28)
        }
        .overlay(alignment: .bottom) {
            if floatingTray {
                WeekTray(open: open, week: (0..<7).map { day.startOfWeek(session.weekStart).adding(days: $0) })
                    .padding(.horizontal, 36).padding(.bottom, 12)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { trayHeight = $0 }
            }
        }
        .background(MiraTheme.paper)
        .sensoryFeedback(.selection, trigger: period)
        .sensoryFeedback(.selection, trigger: day)
        #if os(macOS)
        // ← and → step the period while nothing else has the keys: a text field keeps its
        // arrows, and a sheet is its own window (UI 7, prototype calendar.js:857).
        .focusable()
        .focusEffectDisabled()
        .focused($keys)
        .onAppear { keys = true }
        .onKeyPress(.leftArrow) { step(-1, from: day); return .handled }
        .onKeyPress(.rightArrow) { step(1, from: day); return .handled }
        #endif
        .onAppear(perform: applyLaunchFlags)
        .sheet(item: $sheet) { s in
            switch s {
            case .jump: JumpSheet(day: day, today: today, weekStart: session.weekStart) { setAnchorAnimated($0) }
            case .calendars: CalendarsSheet()
            case .views: viewsSheet(day: day, today: today)
            case .tray: TraySheet(week: (0..<7).map { day.startOfWeek(session.weekStart).adding(days: $0) })
            case .reset: WeeklyResetSheet(today: today)
            }
        }
        .sheet(item: $editing) { EditorSheet(target: $0) }
        // No "Open the day" for the day already open (UX recheck N14).
        .sheet(item: $showing) { e in
            EventSheet(event: e, today: today, openDay: period == .day && e.day == day ? nil : { go($0, .day) })
        }
        .sheet(item: $routine) { RoutineSheet(routine: $0.routine, day: $0.day) }
        // The page's + (build 10): a new event on the day on show,
        // above the floating tray when there is one.
        .offersAdd(.calendar(addDay(day, today: today)))
        .preference(key: AddLiftKey.self, value: floatingTray ? trayHeight : 0)
        .offersNewEvent()
    }

    /// The day the page's + puts a new event on: Day's day, Month's selected day; Week and Year
    /// today when it's in view, else the first day shown.
    private func addDay(_ day: LocalDay, today: LocalDay) -> LocalDay {
        switch period {
        case .day, .month: return day
        case .week:
            let start = day.startOfWeek(session.weekStart)
            return AddTarget.day(today: today, shown: start...start.adding(days: 6))
        case .year:
            let first = LocalDay(year: day.year, month: 1, day: 1) ?? day
            return AddTarget.day(today: today, shown: first...(LocalDay(year: day.year, month: 12, day: 31) ?? first))
        }
    }

    /// Debug launch flags, for screenshots: -MiraCalPeriod week -MiraCalStyle Blocks
    private func applyLaunchFlags() {
        let d = UserDefaults.standard
        guard let p = d.string(forKey: "MiraCalPeriod").flatMap(Period.init(rawValue:)) else { return }
        remember { m in
            m.scale = p.rawValue
            if let st = d.string(forKey: "MiraCalStyle") { m.setView(st, for: p.rawValue, phone: phone) }
        }
    }

    /// A new scale swaps header and page together, at once: animated, the header lagged and Day's
    /// page showed under Week's title for a moment (UX recheck N22).
    private func go(_ d: LocalDay, _ p: Period) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            remember { $0.scale = p.rawValue; $0.setAnchor(d, today: session.today) }
        }
    }

    private func setAnchorAnimated(_ d: LocalDay?) {
        withAnimation(MiraTheme.Motion.spring) { setAnchor(d) }
    }

    // MARK: Header

    private func views(day: LocalDay, today: LocalDay) -> (all: [(id: String, label: String)], current: String) {
        switch period {
        case .day:
            let label = { (v: DayStyle) in v == .todo && day < today ? "Done" : CalStyleNames.label(v.rawValue) }
            return (dayViews(day, today: today).map { ($0.rawValue, label($0)) }, dayStyle(day, today: today).rawValue)
        case .week: return (weekViews.map { ($0.rawValue, CalStyleNames.label($0.rawValue)) }, weekStyle.rawValue)
        case .month: return (monthViews.map { ($0.rawValue, CalStyleNames.label($0.rawValue)) }, monthStyle.rawValue)
        case .year: return (YearStyle.allCases.map { ($0.rawValue, $0.rawValue) }, yearStyle.rawValue)
        }
    }

    @ViewBuilder
    private func header(day: LocalDay, today: LocalDay) -> some View {
        let scales: [(Period, String)] = [(.day, "Day"), (.week, "Week"), (.month, "Month"), (.year, "Year")]
        let n = neighbours(day: day, today: today)
        let v = views(day: day, today: today)
        CalHeader(scale: scaleBinding, scales: scales, views: v.all, view: v.current, pickView: setView,
                  kicker: n.kicker, isNow: n.isNow, title: n.title, prev: n.prev, next: n.next, phone: phone,
                  goPrev: { step(-1, from: day) }, goNext: { step(1, from: day) }, goToday: { setAnchorAnimated(nil) },
                  jump: { sheet = .jump }, settings: { sheet = .calendars }, openViews: { sheet = .views })
    }

    private func viewsSheet(day: LocalDay, today: LocalDay) -> some View {
        let v = views(day: day, today: today)
        return CalViewsSheet(options: v.all, current: v.current,
                             pick: { setView($0); sheet = nil },
                             calendars: { sheet = .calendars })
    }

    private var scaleBinding: Binding<Period> {
        Binding(get: { period }, set: { p in
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { remember { $0.scale = p.rawValue } }
        })
    }

    private func weekLabel(_ start: LocalDay) -> String {
        let end = start.adding(days: 6)
        if start.month == end.month { return "\(Labels.shortMonthName(start.month)) \(start.day)–\(end.day)" }
        return "\(Labels.shortMonthName(start.month)) \(start.day) – \(Labels.shortMonthName(end.month)) \(end.day)"
    }

    private func neighbours(day: LocalDay, today: LocalDay) -> (kicker: String, isNow: Bool, title: String, prev: String, next: String) {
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
        let d: LocalDay
        switch period {
        case .day: d = day.adding(days: n)
        case .week: d = day.adding(days: 7 * n)
        case .month: d = day.firstOfMonth.addingClamped(months: n)
        case .year: d = day.firstOfMonth.addingClamped(months: 12 * n)
        }
        setAnchorAnimated(d)
    }

    // MARK: Actions

    private func open(_ thing: CalendarThing) {
        switch thing {
        case .item(let item):
            // Opened from Calendar: the card offers "Open the day", and "Check off late" on a past day (UI 14).
            editing = EditorTarget(mode: .edit(item.entry, day: item.day), openDay: { go($0, .day) },
                                   shownDay: period == .day ? item.day : nil)
        case .event(let e): showing = e
        // A routine opens its steps for that day, as on Today (UI 2).
        case .routine(let r, let d): routine = RoutineOnDay(routine: r, day: d)
        }
    }
}

/// The Calendar's sheets, one at a time.
enum CalSheet: Identifiable {
    case jump, calendars, views, tray, reset
    var id: String {
        switch self {
        case .jump: "jump"
        case .calendars: "calendars"
        case .views: "views"
        case .tray: "tray"
        case .reset: "reset"
        }
    }
}

/// A routine opened from a calendar day.
struct RoutineOnDay: Identifiable {
    let routine: Routine
    let day: LocalDay
    var id: String { "\(routine.id)-\(day.iso)" }
}

/// Jump to any date: the shared date picker, open, with its type-in field. Picking or typing a
/// date goes there at once (UI 5).
struct JumpSheet: View {
    let day: LocalDay
    let today: LocalDay
    let weekStart: Weekday
    let jump: (LocalDay) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader("Go to")
                DayPicker(day: Binding(get: { day }, set: { d in
                    if let d { jump(d) }
                    dismiss()
                }), today: today, noneLabel: nil, weekStart: weekStart, startsOpen: true)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .miraSheet(.small)
    }
}

/// The view pill's sheet (prototype `cal-views`): each view with what it shows, and the way to
/// the calendars and week start.
struct CalViewsSheet: View {
    let options: [(id: String, label: String)]
    let current: String
    let pick: (String) -> Void
    let calendars: () -> Void

    /// Each view's one line, under its name (build 13, 3.7: kept on iPhone; a test checks every view has one).
    static let what: [String: String] = [
        "Agenda": "a list by time", "Blocks": "the day on the hours", "Journal": "the page you wrote",
        "List": "each day as a list", "Spread": "your notebook pages", "To do": "tasks for the day",
        "Habits": "each habit’s progress", "Projects": "projects in focus", "Grid": "the month as a calendar",
        "Due": "deadlines and dated tasks", "Glance": "all twelve months", "Ahead": "what’s coming up",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHeader("View")
            VStack(spacing: 0) {
                ForEach(options, id: \.id) { o in
                    Button { pick(o.id) } label: {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(o.label).font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink)
                                if let w = Self.what[o.id] {
                                    Text(w).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                                }
                            }
                            Spacer(minLength: 8)
                            if o.id == current { LineIcon(.check, size: 16).foregroundStyle(MiraTheme.ink) }
                        }
                        .padding(.vertical, 10).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(o.id == current ? .isSelected : [])
                    .edgeRule(.bottom)
                }
            }
            Button(action: calendars) {
                HStack(spacing: 8) {
                    LineIcon(.gear, size: 15)
                    Text("Calendars and week start").font(MiraTheme.Fonts.inter(13.5).weight(.semibold))
                    Spacer()
                    LineIcon(.chevR, size: 14)
                }
                .foregroundStyle(MiraTheme.sub).padding(.vertical, 6).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .miraSheet(.small)
    }
}

/// "See your calendar events here too", Connect calendars and Not now, in one slim line above the
/// calendar (build 14, 5.48). When Calendar was refused, the line under it says where to turn it on.
struct CalendarConnectLine: View {
    let notNow: () -> Void
    static let words = "See your calendar events here too."

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                text.fixedSize()
                Spacer(minLength: 8)
                buttons.fixedSize()
            }
            VStack(alignment: .leading, spacing: 6) {
                text
                buttons
            }
        }
        .padding(.vertical, 6)
        .edgeRule(.bottom, MiraTheme.rule)
    }

    private var text: some View {
        Text(Self.words).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var buttons: some View {
        HStack(spacing: 6) {
            ConnectCalendarButton()
            Button("Not now", action: notNow).buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
        }
    }
}
