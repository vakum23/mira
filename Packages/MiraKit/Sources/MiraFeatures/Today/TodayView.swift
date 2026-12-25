import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// Today, the Mira side (prototype `today.js` miraSide): the greeting with Mira's line and the
/// sky chip, the Stationery schedule, the ritual card, today's tasks with the Anytime fold,
/// habits, living trackers and From your page. Everything is a query over the store.
///
/// Mac: schedule | ritual, tasks, habits | trackers, From your page.
/// iPad landscape: schedule | ritual, tasks, habits, From your page; trackers in a row under both.
/// iPad portrait: ritual and schedule, then tasks | habits and From your page, then trackers.
/// iPhone: Day, To do and Habits tabs, so no section runs long.
public struct TodayView: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.miraLayout) private var miraLayout
    @Environment(\.openPlace) private var openPlace
    @State private var section: PhoneTab = .day
    /// The iPhone picked its first tab for this visit (To do when the schedule is empty, 5.7).
    @State private var pickedTab = false
    @State private var editing: EditorTarget?
    @State private var moving: MovingItem?
    @State private var sky: SkyReading?
    @State private var sideHeight: CGFloat = 0
    /// Sheets and half-typed lines, kept above the layouts so a turn keeps them (review UI 1).
    @State private var ui = TodayState()
    /// Her order of Today's cards, kept on this device (build 12); empty is the usual order.
    @AppStorage("mira.todayCards") private var cardOrderRaw = ""

    enum PhoneTab: Hashable { case day, todo, habits }
    enum Layout { case mac, padL, padP, phone }

    public init() {}

    /// Read from the page's size on every layout pass, never kept: a stored width could stay at
    /// landscape's after a turn back to portrait once the page keeps its identity (review UI 1).
    /// Opens a tracker the way its tile does: a book or show asks "Mark as finished?" (from the
    /// widget's Finished) or where she stopped; a film or game opens its thing; a mood its faces;
    /// a typed number its amount. A tracker Mira reads (Health, calendar) opens the trackers.
    private func openTracker(_ t: Tracker, finish: Bool) {
        if t.mode == .thing {
            let item = session.queries.item(of: t)
            let type = session.queries.thing(of: t)?.type ?? t.config.itemType ?? .book
            if session.queries.thing(of: t) == nil { ui.findingNext = t }
            else if finish && item?.isDone != true { ui.finishing = t }
            else if !ThingUnit.of(type).isYes && item?.isDone != true { ui.stopping = t }
            else { ui.opened = item }
        } else if t.kind == .mood || (t.config.resolvedMode == .check && t.config.check == .faces) {
            ui.mood = t
        } else if t.takesManualLogs, t.config.resolvedMode == .number || t.kind == .sleep {
            ui.amount = t
        } else if !t.takesManualLogs {
            ui.library = true
        }
    }

    /// The shared rule (`MiraLayout`, worked out in RootView from the page's size), so Today and
    /// every other place agree. Side by side only when the screen is wider than tall: a big iPad
    /// in portrait keeps the schedule full width (prototype padP).
    private func layout(_ size: CGSize) -> Layout {
        switch miraLayout {
        case .mac: return .mac
        case .padL: return .padL
        case .padP: return .padP
        case .phone: return .phone
        }
    }

    public var body: some View {
        let _ = session.revision
        let today = session.today
        let minute = session.minuteNow()

        GeometryReader { geo in
        let size = geo.size
        let layout = layout(size)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TodayHeader(today: today, minute: minute, sky: sky, phone: layout == .phone, stacked: layout == .phone || layout == .padP)
                    .padding(.bottom, layout == .phone ? 12 : 22)
                SampleCard().padding(.bottom, layout == .phone ? 12 : 18)
                switch layout {
                case .mac: mac(today: today, minute: minute)
                case .padL: padL(today: today, minute: minute, size: size)
                case .padP: padP(today: today, minute: minute, size: size)
                case .phone: phone(today: today, minute: minute)
                }
            }
            .miraPagePadding(miraLayout, top: layout == .phone ? 8 : 18, bottom: 28)
        }
        }
        .background(MiraTheme.paper)
        .task(id: connections?.revision ?? 0) {
            sky = await connections?.sky?.reading()
            // The Today widget's date line shows the same sky (review widgets 14).
            if let sky { SkyShare.save(day: session.today.iso, temperature: sky.temperature, summary: sky.summary, session.defaults) }
        }
        .environment(ui)
        .sheet(item: $editing) { target in EditorSheet(target: target) }
        .sheet(item: $ui.routine) { r in RoutineSheet(routine: r, day: today) }
        .sheet(item: $ui.event) { EventSheet(event: $0, today: today) }
        // The page's + (build 10): a new event today on Day (and wherever Today is one page), a
        // task for today on To do, a habit on Habits.
        .offersAdd(.today(!miraLayout.isPhone ? .day : section == .todo ? .todo : section == .habits ? .habits : .day, today))
        .offersNewEvent()
        .sheet(item: $ui.mood) { t in MoodSheet(tracker: t, today: today) }
        .sheet(item: $ui.amount) { t in
            if t.mode == .thing {
                // Pages or episodes of a book or show add on, and may ask "finished?".
                AmountSheet(tracker: t) { v in session.perform { $0.logThing(t, amount: v, on: today).undo } }
            } else {
                // A number's day is set, not only added to, so a wrong one can be put right
                // (build 13, spec 1.9); its + buttons still add.
                DayTotalSheet(tracker: t, day: today)
            }
        }
        .sheet(item: $ui.redating) { t in NewDateSheet(tracker: t, today: today) }
        .sheet(item: $ui.editingTracker) { t in TrackerBuilderSheet(tracker: t) }
        .sheet(item: $ui.stopping) { t in WhereDidYouStopSheet(tracker: t, today: today) }
        .sheet(item: $ui.findingNext) { t in
            let type = session.queries.thing(of: t)?.type ?? t.config.itemType ?? .book
            ThingFindSheet(title: t.name.capitalizedFirst, type: TrackerSuggest.lookupRow(for: type)) { p in
                try? session.perform { try $0.follow(t, p) }
            }
        }
        .sheet(item: $ui.opened) { ItemSheet(item: $0) }
        .trackerLibrary(isPresented: $ui.library)
        .sheet(item: $ui.finishing) { t in
            let type = session.queries.thing(of: t)?.type ?? t.config.itemType ?? .book
            ConfirmSheet(title: "Mark as finished?",
                         message: "Your \(session.queries.collection(for: type)?.finishTag.map { "“\($0)” tag" } ?? "finish tag") goes on it.",
                         confirmLabel: "Mark as finished", danger: false) {
                session.perform { $0.finishThing(t, on: today) }
            }
        }
        // A tracker widget's tap opens that tracker here (MiraLink keeps its id).
        .onChange(of: session.opening, initial: true) { _, o in
            guard case .tracker(let id, let finish)? = o else { return }
            session.opening = nil
            if let t = session.queries.trackers().first(where: { $0.id == id }) { openTracker(t, finish: finish) }
        }
        .sheet(item: $moving) { m in
            MoveToSheet(title: m.item.title, today: today, current: m.item.day,
                        startMinute: m.item.startMinute, durationMinutes: m.item.durationMinutes,
                        anytime: m.item.entry.kind != .event) { target in
                session.perform { $0.move(m.item.entry, to: target, scope: m.item.isOccurrence ? .thisDayOnly : .everyTime, from: m.item.day) }
            }
        }
    }

    // MARK: Layouts

    private func schedule(_ today: LocalDay, _ minute: Int, hourHeight: CGFloat, margin: CGFloat, fold: Int? = nil,
                          compact: Bool = false, gutter: CGFloat = 58) -> some View {
        ScheduleCard(today: today, minute: minute, sky: sky, hourHeight: hourHeight, marginWidth: margin,
                     foldBefore: fold, compact: compact, gutter: gutter, open: open, move: { moving = MovingItem(item: $0) },
                     edit: editDirect, showToDo: miraLayout.isPhone ? { section = .todo } : nil)
    }

    private func tasks(_ today: LocalDay) -> some View {
        VStack(spacing: 18) {
            PlanMyDayCard(today: today)
            TasksCard(today: today, open: open, move: { moving = MovingItem(item: $0) },
                      edit: { editing = EditorTarget(mode: .edit($0, day: nil)) }, editItem: editDirect)
        }
    }

    /// The schedule's hour height that lets it end with the column beside it (44–60 on iPad, 46–64 on Mac).
    private func fitted(min lo: CGFloat, cap: CGFloat) -> CGFloat {
        guard sideHeight > 0 else { return lo }
        return Swift.min(cap, Swift.max(lo, (sideHeight - 110) / 16))
    }

    private func eveningFold(_ minute: Int) -> Int? {
        DayPhase(minute: minute) == .evening ? max(7, minute / 60 - 5) : nil
    }

    @ViewBuilder
    private func mac(today: LocalDay, minute: Int) -> some View {
        HStack(alignment: .top, spacing: 20) {
            schedule(today, minute, hourHeight: fitted(min: 46, cap: 64), margin: 120, fold: eveningFold(minute))
                .frame(maxWidth: 548)
            VStack(spacing: 18) {
                RitualCard(today: today, minute: minute, open: open)
                NoticedLine(today: today)
                NudgeAskLine()
                cards([.tasks, .habits], today: today, trackerColumns: 2, pageMax: 4)
            }
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sideHeight = $0 }
            VStack(spacing: 18) {
                cards([.trackers, .fromPage], today: today, trackerColumns: 2, pageMax: 4)
            }
            .frame(maxWidth: 424)
        }
    }

    /// The iPad schedule's hour: the card runs about three quarters of the screen's height, and
    /// an hour is never shorter than 56 points. It sets its own size and never shrinks to fit
    /// what's beside it (astrid, Dec 19: "make it way longer and a little wider").
    private func padHour(_ height: CGFloat) -> CGFloat {
        guard height > 0 else { return 56 }
        return Swift.max(56, (height * 0.75 - 110) / 16)
    }

    /// iPad landscape's Schedule card width for a page this wide: two thirds of the room inside
    /// the page's margins (astrid: 5/8 to 3/4 of the screen). Tested at every iPad's width.
    /// In a narrow window (Split View, Stage Manager) never under 5/8 of it (build 13: about 0.62
    /// at 1000 wide).
    static func padScheduleWidth(_ pageWidth: CGFloat) -> CGFloat {
        Swift.max((Swift.max(0, pageWidth - 56) * 0.66).rounded(), (pageWidth * 5 / 8).rounded(.up))
    }

    @ViewBuilder
    private func padL(today: LocalDay, minute: Int, size: CGSize) -> some View {
        // The schedule takes two thirds of the width (astrid: 5/8 to 3/4); Today, Habits and
        // From your page share the column beside it, and From your page fills what's left.
        HStack(alignment: .top, spacing: 18) {
            schedule(today, minute, hourHeight: padHour(size.height), margin: 120, fold: eveningFold(minute))
                .frame(width: Self.padScheduleWidth(size.width))
            VStack(spacing: 18) {
                RitualCard(today: today, minute: minute, open: open)
                NoticedLine(today: today)
                NudgeAskLine()
                cards([.tasks, .habits, .fromPage], today: today, trackerColumns: 3, pageMax: 14, fills: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .fixedSize(horizontal: false, vertical: true)
        TrackersCard(today: today, columns: 3).padding(.top, 18)
    }

    @ViewBuilder
    private func padP(today: LocalDay, minute: Int, size: CGSize) -> some View {
        VStack(spacing: 16) {
            RitualCard(today: today, minute: minute, open: open)
            NoticedLine(today: today)
            NudgeAskLine()
            schedule(today, minute, hourHeight: padHour(size.height), margin: 150, fold: eveningFold(minute))
        }
        // Trackers sit beside the list, under Habits, and From your page takes what's left: the
        // right column runs as long as the left instead of stopping after Habits (UX recheck P2).
        HStack(alignment: .top, spacing: 16) {
            tasks(today).frame(maxWidth: .infinity, alignment: .top)
            VStack(spacing: 16) {
                cards([.habits, .trackers, .fromPage], today: today, trackerColumns: 2, pageMax: 14, fills: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 18)
    }

    @ViewBuilder
    private func phone(today: LocalDay, minute: Int) -> some View {
        let record = session.queries.dayRecord(on: today)
        let phase = DayPhase(minute: minute)
        // "Schedule", not "Day": the switch above already says Day (build 13, 3.6).
        SectionTabs([(.day, "Schedule"), (.todo, "To do"), (.habits, "Habits")], selection: $section)
            .padding(.bottom, 12)
            // An empty schedule isn't the first thing she sees when there are things to do (5.7).
            .onAppear {
                guard !pickedTab else { return }
                pickedTab = true
                let empty = ScheduleCard.isEmpty(session.queries, events: calendarEvents(connections, today), on: today)
                if DayCountWords.opensOnToDo(scheduleEmpty: empty, toDo: session.queries.openToDo(on: today, today: today)) {
                    section = .todo
                }
            }
        VStack(spacing: 14) {
            switch section {
            case .day:
                if (phase == .morning && record?.startedAt == nil && record?.dismissedStart != true) || phase == .evening {
                    RitualCard(today: today, minute: minute, open: open)
                }
                NoticedLine(today: today)
                NudgeAskLine()
                schedule(today, minute, hourHeight: 52, margin: 0, fold: max(7, minute / 60 - 1), compact: true, gutter: 44)
            case .todo:
                if phase != .evening, record?.startedAt != nil {
                    IntentLine(record: record)
                }
                cards([.tasks, .fromPage], today: today, trackerColumns: 2, pageMax: 3)
            case .habits:
                cards([.habits, .trackers], today: today, trackerColumns: 2, pageMax: 3, bareTrackers: true)
            }
        }
        // One tab at a time: they swap at once, so two never show over each other.
        .id(section)
        .transition(.identity)
    }

    // MARK: Her order of the cards (build 12)

    /// The cards of one column in her order. A long press on a card (away from its own rows)
    /// offers Move up / Move down among the cards shown there, and VoiceOver has the same; the
    /// order is kept on this device and the toast offers Undo. From your page fills what's left
    /// of its column only when it is last.
    @ViewBuilder
    private func cards(_ column: [TodayCard], today: LocalDay, trackerColumns: Int, pageMax: Int,
                       fills: Bool = false, bareTrackers: Bool = false) -> some View {
        let order = TodayCardOrder(cardOrderRaw)
        // A card with nothing to show isn't there to move past.
        let shown = column.filter { $0 != .fromPage || FromYourPage.shows(session.queries, today: today) }
        let arranged = order.arrange(shown)
        ForEach(arranged, id: \.self) { card in
            switch card {
            case .tasks: tasks(today).modifier(TodayCardMoves(card: card, moves: cardMoves(card, order, shown)))
            case .habits: HabitsCard(today: today).modifier(TodayCardMoves(card: card, moves: cardMoves(card, order, shown)))
            case .trackers:
                Group {
                    if bareTrackers {
                        VStack(alignment: .leading, spacing: 0) {
                            TrackersHeader()
                            TrackersGrid(today: today, columns: trackerColumns)
                        }
                    } else {
                        TrackersCard(today: today, columns: trackerColumns)
                    }
                }
                .modifier(TodayCardMoves(card: card, moves: cardMoves(card, order, shown)))
            case .fromPage:
                FromYourPage(today: today, max: pageMax, fills: fills && card == arranged.last)
                    .modifier(TodayCardMoves(card: card, moves: cardMoves(card, order, shown)))
            }
        }
    }

    private func cardMoves(_ card: TodayCard, _ order: TodayCardOrder, _ column: [TodayCard]) -> ReorderMoves {
        let up = order.moving(card, by: -1, in: column)
        let down = order.moving(card, by: 1, in: column)
        return ReorderMoves(up: up.map { o in { setCardOrder(o, card) } }, down: down.map { o in { setCardOrder(o, card) } })
    }

    /// Saves the new order and shows "Habits · moved" with Undo, which puts the old one back.
    private func setCardOrder(_ order: TodayCardOrder, _ card: TodayCard) {
        let was = cardOrderRaw
        withAnimation(.snappy) { cardOrderRaw = order.stored }
        let store = $cardOrderRaw
        session.show(Undo("\(card.name) · moved") { withAnimation(.snappy) { store.wrappedValue = was } })
    }

    private func open(_ item: DayItem) {
        editing = EditorTarget(mode: .edit(item.entry, day: item.day))
    }

    /// A long-press menu's "Edit" goes straight to the editor (build 13, 2.9: it opened the card,
    /// where Edit had to be pressed again).
    private func editDirect(_ item: DayItem) {
        editing = EditorTarget(mode: .edit(item.entry, day: item.day), direct: true)
    }

    struct MovingItem: Identifiable {
        let item: DayItem
        var id: String { item.id }
    }
}

// MARK: - Header

/// "THURSDAY · DECEMBER 17 · 2:20 PM  Fri ›", "Good afternoon, Vera", Mira's line and the sky chip.
struct TodayHeader: View {
    let today: LocalDay
    let minute: Int
    let sky: SkyReading?
    let phone: Bool
    var stacked = false
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace

    /// "THURSDAY · DECEMBER 17": the day, with no time.
    static func dateLine(_ day: LocalDay) -> String {
        "\(Weekday.name(day.weekday)) · \(Labels.monthName(day.month)) \(day.day)".uppercased()
    }

    private var greeting: String {
        let h = minute / 60
        let hello = h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : "Good evening"
        guard let name = session.preferences.name, !name.isEmpty else { return hello }
        return "\(hello), \(name)"
    }

    /// "‹ Wed" and "Fri ›" beside today's date: yesterday and tomorrow, opened in Calendar.
    static func dayLinks(today: LocalDay) -> [(day: LocalDay, words: String, said: String)] {
        let yesterday = today.adding(days: -1), tomorrow = today.adding(days: 1)
        return [(yesterday, "‹ \(Weekday.name(yesterday.weekday).prefix(3))", "Open yesterday in Calendar"),
                (tomorrow, "\(Weekday.name(tomorrow.weekday).prefix(3)) ›", "Open tomorrow in Calendar")]
    }

    private var dateWords: some View {
        Text(Self.dateLine(today)).font(MiraTheme.Fonts.kicker).tracking(1.5).foregroundStyle(MiraTheme.sub)
    }

    /// A day back and a day on (3.9): each opens that day in Calendar, whose "Today" brings you back.
    private var dayLinkButtons: some View {
        HStack(spacing: 0) {
            ForEach(Self.dayLinks(today: today), id: \.day) { link in
                Button { session.opening = .day(link.day); openPlace(.calendar) } label: {
                    Text(link.words).font(MiraTheme.Fonts.kicker).tracking(1.5)
                        .foregroundStyle(MiraTheme.accent)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .frame(minHeight: HitSize.full).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, -13)
                .accessibilityLabel(link.said)
            }
        }
        .fixedSize()
    }

    var body: some View {
        let line = session.queries.miraLine(on: today, minute: minute)
        let left = VStack(alignment: .leading, spacing: 0) {
            // No time: the status bar shows it, and it made the line wrap at large text. "Thu ›"
            // sits level with the date, in the same size (build 14, 5.60).
            // One line while the date and its two links fit whole; at the largest text the links
            // go under the date rather than squeezing it to a word a line (build 14 hand check).
            Fits {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    dateWords.fixedSize()
                    dayLinkButtons
                }
            } narrow: {
                VStack(alignment: .leading, spacing: 4) {
                    // Wraps whole, never "MONDAY · DECEMBER 21…" (UI recheck R5, final recheck).
                    dateWords.lineLimit(nil).fixedSize(horizontal: false, vertical: true)
                    dayLinkButtons.padding(.leading, -6)
                }
            }
            Text(greeting).font(MiraTheme.Fonts.serifItalic(phone ? 28 : 36)).foregroundStyle(MiraTheme.ink)
                .padding(.vertical, phone ? 6 : 8)
            if !line.isEmpty {
                HStack(alignment: phone ? .top : .center, spacing: 9) {
                    Orb(size: 13).padding(.top, phone ? 3 : 0)
                    EmojiTitle(line, spaced: false).font(MiraTheme.Fonts.serifItalic(phone ? 14 : 16)).foregroundStyle(MiraTheme.accentInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        if stacked {
            VStack(alignment: .leading, spacing: 12) {
                left
                if let sky { SkyChip(sky: sky, minute: minute, short: phone) }
            }
            .miraEntrance()
        } else {
            HStack(alignment: .bottom, spacing: 20) {
                left
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 12) {
                    // The Mac's Page | Day switch, above the sky chip (prototype today.js:12);
                    // iPhone and iPad carry theirs in the top bar.
                    if Device.isMac {
                        MiraSegment(TodaySwitch.options,
                                    selection: Binding(get: { false }, set: { if $0 { openPlace(.notebook) } }),
                                    small: true)
                    }
                    if let sky { SkyChip(sky: sky, minute: minute, short: false) }
                }
            }
            .miraEntrance()
        }
    }
}

/// The sky chip: weather icon, 57°, "Clear and bright" | "Sunset 4:53 · 2h 33m of light left".
struct SkyChip: View {
    let sky: SkyReading
    let minute: Int
    let short: Bool

    var body: some View {
        let night = sky.sunset.map { minute >= $0 } ?? false || sky.sunrise.map { minute < $0 } ?? false
        let icon: MiraIcon = night ? .moon : sky.symbol == .fog || sky.symbol == .cloud || sky.symbol == .rain || sky.symbol == .snow ? .fog : .sun
        HStack(spacing: short ? 8 : 10) {
            LineIcon(icon, size: 18).foregroundStyle(night ? MiraTheme.Today.skyNightIcon : MiraTheme.Today.sun)
            if let t = sky.temperature {
                Text("\(t)°").font(MiraTheme.Fonts.serif(short ? 17 : 19)).foregroundStyle(MiraTheme.ink)
            }
            if !short, let d = sky.summary {
                Text(night && sky.symbol == .sun ? "Clear evening" : d)
            }
            if let light {
                Rectangle().fill(MiraTheme.line).frame(width: 1, height: 18)
                // As many lines as it takes at the largest sizes, not "2h 33m of ligh…" (UI R5).
                light.lineLimit(nil).fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(MiraTheme.Fonts.inter(short ? 12 : 13))
        .foregroundStyle(MiraTheme.sub)
        .lineLimit(1)
        .padding(.horizontal, short ? 12 : 18)
        .padding(.vertical, 6)
        .frame(minHeight: short ? 38 : 44)
        .background(
            LinearGradient(colors: night ? [MiraTheme.Today.skyNightA, MiraTheme.Today.skyNightB]
                                         : [MiraTheme.Today.skyA, MiraTheme.Today.skyB, MiraTheme.Today.skyC],
                           startPoint: UnitPoint(x: 0, y: 0.4), endPoint: UnitPoint(x: 1, y: 0.6)),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MiraTheme.line.opacity(0.6)))
        .shadow(color: Color(red: 90 / 255, green: 60 / 255, blue: 20 / 255).opacity(0.2), radius: 13, y: 10)
        .accessibilityElement(children: .combine)
    }

    private var light: Text? {
        if let rise = sky.sunrise, minute < rise {
            return Text("Sunrise \(Labels.time(minute: rise, withPeriod: false))")
        }
        if let set = sky.sunset, minute < set {
            return Text("Sunset \(Labels.time(minute: set, withPeriod: false))").fontWeight(.semibold).foregroundStyle(MiraTheme.ink)
                + Text(" · \(Labels.duration(minutes: set - minute)) of light left")
        }
        if let rise = sky.sunrise {
            return Text("Sunrise \(Labels.time(minute: rise, withPeriod: false))").fontWeight(.semibold).foregroundStyle(MiraTheme.ink) + Text(" tomorrow")
        }
        return nil
    }
}

extension Weekday {
    static func name(_ w: Weekday) -> String {
        ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"][w.rawValue]
    }
}

// MARK: - Editor sheet

/// What the item editor opens on.
struct EditorTarget: Identifiable {
    let id = UUID()
    let mode: ItemEditor.Mode
    /// Straight to the editor. Otherwise tapping an item shows what it is first (prototype `item`).
    var direct = false
    /// Opened from Calendar: the card offers "Open the day" and, on a past day, "Check off late"
    /// without Tomorrow or Move to (calendar review, UI 14; prototype `cal-item`).
    var openDay: ((LocalDay) -> Void)? = nil
    /// The day Calendar is already showing: no "Open the day" for it (UX recheck N14).
    var shownDay: LocalDay? = nil
}

/// What a tap on an item opens: the item itself first, then the editor from its Edit button.
struct EditorSheet: View {
    let target: EditorTarget
    @Environment(MiraSession.self) private var session
    @State private var editing = false
    /// From the event form, for its project, people and the rest.
    @State private var everything = false

    var body: some View {
        let context = session.commands.context
        if case .edit(let entry, let day) = target.mode, !target.direct, !editing, entry.kind != .note {
            ItemDetailSheet(entry: entry, day: day, openDay: target.openDay, shownDay: target.shownDay) { withAnimation(MiraTheme.Motion.ease) { editing = true } }
        } else if case .edit(let entry, let day) = target.mode, !everything, entry.kind == .event, entry.state == .filed, entry.isTimed {
            EventForm(mode: .mira(entry, day: day), today: session.today, openDay: nil,
                      more: { withAnimation(MiraTheme.Motion.ease) { everything = true } })
        } else {
            ItemEditor(target.mode,
                       projects: session.queries.projects().filter { $0.status != .done },
                       areas: (try? context.fetch(FetchDescriptor<Area>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [],
                       people: (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [])
        }
    }
}

/// One item, as itself: the title (struck when done), Mira's pencil, when, where it came from and
/// its project, its steps (build 13, 2.13), then Mark done · Tomorrow · Move to… · Anytime · Edit ·
/// Delete.
struct ItemDetailSheet: View {
    let entry: Entry
    let day: LocalDay?
    /// From Calendar: "Open the day", and a past day's task is checked off late.
    var openDay: ((LocalDay) -> Void)? = nil
    var shownDay: LocalDay? = nil
    let edit: () -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openPlace) private var openPlace
    @State private var moving = false

    var body: some View {
        let _ = session.revision
        let on = day ?? entry.day ?? session.today
        let item = entry.isRepeating ? session.queries.items(on: on).first { $0.entry.id == entry.id } : nil
        let done = item?.isDone ?? entry.isDone
        // A day gone by, seen from Calendar: it can be checked off late, and moved to today or any
        // day (build 13: the prototype hid every move, so a missed task stayed stuck in the past).
        let late = openDay != nil && on < session.today
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                EmojiTitle(entry.title).font(MiraTheme.Fonts.sheetTitle).foregroundStyle(done ? MiraTheme.sub : MiraTheme.ink)
                    .strikethrough(done, color: MiraTheme.ink.opacity(0.5))
                if let mark = entry.sourceLine?.marginNote, !done { PencilNote(mark, size: 18) }
            }
            VStack(alignment: .leading, spacing: 0) {
                if let when = whenLine(on) { row("When", Text(when).font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.ink)) }
                if let p = entry.project {
                    row("Project", Button { dismiss(); session.opening = .project(p.id); openPlace(.vision) } label: {
                        Text("\(p.title.withoutEmoji(sharedWith: entry.title)) →").font(MiraTheme.Fonts.inter(14).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                    }.buttonStyle(.plain))
                }
                if !entry.livePeople.isEmpty {
                    // Each person opens their page in Library, as the project opens in Vision (2.3).
                    row("With", FlowLayout(spacing: 10, rowSpacing: 4) {
                        ForEach(entry.livePeople) { person in
                            Button { dismiss(); session.opening = .person(person.id); openPlace(.library) } label: {
                                Text("\(person.name) →").font(MiraTheme.Fonts.inter(14).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                                    .hitArea(minHeight: HitSize.chip)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens \(person.name)")
                        }
                    })
                }
                if !entry.body.isEmpty {
                    row("Notes", Text(entry.body).font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.ink).lineLimit(4))
                }
                if let line = entry.sourceLine?.shownText {
                    row("Written", Text(line).font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(MiraTheme.Today.pageInk))
                }
            }
            // Its steps, each ticked here as anywhere (build 13, 2.13: the card showed none).
            if !entry.subtasks.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text("STEPS · \(entry.subtasks.filter(\.isDone).count) OF \(entry.subtasks.count)")
                        .font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.2).foregroundStyle(MiraTheme.faint)
                        .padding(.bottom, 4)
                    ForEach(entry.subtasks) { sub in
                        HStack(spacing: 10) {
                            Check(isDone: sub.isDone, size: 18, label: sub.title) {
                                session.perform { $0.toggleSubtask(sub.id, of: entry) }
                            }
                            Text(sub.title).font(MiraTheme.Fonts.inter(14)).foregroundStyle(sub.isDone ? MiraTheme.sub : MiraTheme.ink)
                                .strikethrough(sub.isDone, color: MiraTheme.sub)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: 36)
                    }
                }
            }
            FlowLayout(spacing: 8) {
                if entry.kind == .task {
                    Button(done ? "Mark not done" : late ? "Check off late" : "Mark done") {
                        session.tick(entry, on: on)
                    }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    if !done && late {
                        Button("Move to today") {
                            session.perform { $0.move(entry, to: .day(session.today), scope: entry.isRepeating ? .thisDayOnly : .everyTime, from: on) }
                            dismiss()
                        }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    }
                    if !done && !late {
                        // The real tomorrow, never its own day + 1; on tomorrow already, "Today" (review R).
                        let quick = QuickMove.choice(for: entry.day == nil && day == nil ? nil : on, today: session.today)
                        Button(quick.label) {
                            session.perform { $0.move(entry, to: .day(quick.target(today: session.today)), scope: .thisDayOnly, from: on) }
                            dismiss()
                        }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    }
                }
                if !done || !late {
                    Button("Move to…") { moving = true }.buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
                if let openDay, shownDay != on {
                    Button("Open the day") { dismiss(); openDay(on) }.buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
                if entry.kind == .task, entry.day != nil, !entry.isRepeating, !late {
                    Button("Anytime") { session.perform { $0.move(entry, to: .anytime) }; dismiss() }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
                Button(action: edit) { HStack(spacing: 5) { LineIcon(.pencil, size: 12); Text("Edit") } }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                // Delete goes to Trash with Undo; one day of a repeat is "Skip this time" (2.13, 1.5).
                Button(MiraDomain.Commands.deleteWord(repeating: entry.isRepeating, onADay: true)) {
                    session.perform { $0.delete(entry, on: entry.isRepeating ? on : nil) }
                    dismiss()
                }
                .buttonStyle(MiraButtonStyle(kind: .danger, small: true))
            }
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.small)
        .sensoryFeedback(.success, trigger: done)
        .sheet(isPresented: $moving) {
            MoveToSheet(title: entry.title, today: session.today, current: entry.day,
                        startMinute: entry.startMinute, durationMinutes: entry.durationMinutes,
                        anytime: entry.kind != .event) { target in
                session.perform { $0.move(entry, to: target, scope: entry.isRepeating ? .thisDayOnly : .everyTime, from: on) }
                dismiss()
            }
        }
    }

    private func whenLine(_ on: LocalDay) -> String? {
        let today = session.today
        if let start = entry.startMinute {
            let len = entry.durationMinutes ?? 60
            return "\(Labels.day(on, today: today)) · \(Labels.time(minute: start)) – \(Labels.time(minute: start + len)) · \(Labels.duration(minutes: len))"
        }
        if entry.day != nil || day != nil { return Labels.day(on, today: today) }
        return entry.kind == .task ? "Anytime" : nil
    }

    private func row<V: View>(_ key: String, _ value: V) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(key.uppercased()).font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.2).foregroundStyle(MiraTheme.faint)
                .frame(width: 66, alignment: .leading)
            value
            Spacer(minLength: 0)
        }
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
    }
}

/// A Today card's Move up / Move down: its long-press menu (rows with menus of their own keep
/// theirs) and the same as VoiceOver actions.
private struct TodayCardMoves: ViewModifier {
    let card: TodayCard
    let moves: ReorderMoves
    func body(content: Content) -> some View {
        if moves.isEmpty {
            content
        } else {
            content
                #if !os(watchOS)
                .contextMenu { ReorderMenuItems(moves) }
                #endif
                .accessibilityActions {
                    if let up = moves.up { Button("Move \(card.name) up", action: up) }
                    if let down = moves.down { Button("Move \(card.name) down", action: down) }
                }
        }
    }
}
