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
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.openPlace) private var openPlace
    @State private var section: PhoneTab = .day
    @State private var editing: EditorTarget?
    @State private var moving: MovingItem?
    @State private var sky: SkyReading?
    @State private var width: CGFloat = 0
    @State private var sideHeight: CGFloat = 0

    enum PhoneTab: Hashable { case day, todo, habits }
    enum Layout { case mac, padL, padP, phone }

    public init() {}

    private var layout: Layout {
        if Device.isMac { return width < 900 ? .padP : .mac }
        if sizeClass == .compact { return .phone }
        return width >= 880 ? .padL : .padP
    }

    public var body: some View {
        let _ = session.revision
        let today = session.today
        let minute = session.minuteNow()

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TodayHeader(today: today, minute: minute, sky: sky, phone: layout == .phone, stacked: layout == .phone || layout == .padP)
                    .padding(.bottom, layout == .phone ? 12 : 22)
                switch layout {
                case .mac: mac(today: today, minute: minute)
                case .padL: padL(today: today, minute: minute)
                case .padP: padP(today: today, minute: minute)
                case .phone: phone(today: today, minute: minute)
                }
            }
            .padding(.horizontal, layout == .phone ? 16 : 28)
            .padding(.top, layout == .phone ? 8 : 18)
            .padding(.bottom, 28)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(MiraTheme.paper)
        .task(id: connections?.revision ?? 0) { sky = await connections?.sky?.reading() }
        .sheet(item: $editing) { target in EditorSheet(target: target) }
        .sheet(item: $moving) { m in
            MoveToSheet(title: m.item.title, today: today, current: m.item.day,
                        startMinute: m.item.startMinute, durationMinutes: m.item.durationMinutes) { target in
                session.perform { $0.move(m.item.entry, to: target, scope: m.item.isOccurrence ? .thisDayOnly : .everyTime, from: m.item.day) }
            }
        }
    }

    // MARK: Layouts

    private func schedule(_ today: LocalDay, _ minute: Int, hourHeight: CGFloat, margin: CGFloat, fold: Int? = nil,
                          compact: Bool = false, gutter: CGFloat = 58) -> some View {
        ScheduleCard(today: today, minute: minute, sky: sky, hourHeight: hourHeight, marginWidth: margin,
                     foldBefore: fold, compact: compact, gutter: gutter, open: open)
    }

    private func tasks(_ today: LocalDay) -> some View {
        TasksCard(today: today, open: open, move: { moving = MovingItem(item: $0) })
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
                RitualCard(today: today, minute: minute)
                tasks(today)
                HabitsCard(today: today)
            }
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sideHeight = $0 }
            VStack(spacing: 18) {
                TrackersCard(today: today, columns: 2)
                FromYourPage(today: today, max: 4)
            }
            .frame(maxWidth: 424)
        }
    }

    @ViewBuilder
    private func padL(today: LocalDay, minute: Int) -> some View {
        HStack(alignment: .top, spacing: 18) {
            schedule(today, minute, hourHeight: fitted(min: 44, cap: 60), margin: 120, fold: eveningFold(minute))
                .frame(maxWidth: 540)
            VStack(spacing: 18) {
                RitualCard(today: today, minute: minute)
                tasks(today)
                HabitsCard(today: today)
                FromYourPage(today: today, max: 4)
            }
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sideHeight = $0 }
        }
        TrackersCard(today: today, columns: 3).padding(.top, 18)
    }

    @ViewBuilder
    private func padP(today: LocalDay, minute: Int) -> some View {
        VStack(spacing: 16) {
            RitualCard(today: today, minute: minute)
            schedule(today, minute, hourHeight: 46, margin: 150, fold: eveningFold(minute))
        }
        HStack(alignment: .top, spacing: 16) {
            tasks(today).frame(maxWidth: .infinity)
            VStack(spacing: 16) {
                HabitsCard(today: today)
                FromYourPage(today: today, max: 3)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 18)
        TrackersCard(today: today, columns: 3).padding(.top, 18)
    }

    @ViewBuilder
    private func phone(today: LocalDay, minute: Int) -> some View {
        let record = session.queries.dayRecord(on: today)
        let phase = DayPhase(minute: minute)
        SectionTabs([(.day, "Day"), (.todo, "To do"), (.habits, "Habits")], selection: $section)
            .padding(.bottom, 12)
        VStack(spacing: 14) {
            switch section {
            case .day:
                if (phase == .morning && record?.startedAt == nil && record?.dismissedStart != true) || phase == .evening {
                    RitualCard(today: today, minute: minute)
                }
                schedule(today, minute, hourHeight: 52, margin: 0, fold: max(7, minute / 60 - 1), compact: true, gutter: 44)
            case .todo:
                if phase != .evening, record?.startedAt != nil || record?.dismissedStart == true {
                    IntentLine(record: record)
                }
                tasks(today)
                FromYourPage(today: today, max: 3)
            case .habits:
                HabitsCard(today: today)
                TrackersGrid(today: today, columns: 2)
            }
        }
        .id(section)
        .transition(.opacity.combined(with: .offset(y: 8)))
        .animation(MiraTheme.Motion.ease, value: section)
    }

    private func open(_ item: DayItem) {
        editing = EditorTarget(mode: .edit(item.entry, day: item.day))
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

    private var greeting: String {
        let h = minute / 60
        let hello = h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : "Good evening"
        guard let name = session.preferences.name, !name.isEmpty else { return hello }
        return "\(hello), \(name)"
    }

    var body: some View {
        let tomorrow = today.adding(days: 1)
        let line = session.queries.miraLine(on: today, minute: minute)
        let left = VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text("\(Weekday.name(today.weekday)) · \(Labels.monthName(today.month)) \(today.day) · \(Labels.time(minute: minute))".uppercased())
                    .font(MiraTheme.Fonts.kicker).tracking(1.5).foregroundStyle(MiraTheme.sub)
                Button { openPlace(.calendar) } label: {
                    Text("\(Weekday.name(tomorrow.weekday).prefix(3)) ›").font(MiraTheme.Fonts.inter(11).weight(.semibold)).tracking(1.1)
                        .foregroundStyle(MiraTheme.accent)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tomorrow")
            }
            Text(greeting).font(MiraTheme.Fonts.serifItalic(phone ? 28 : 36)).foregroundStyle(MiraTheme.ink)
                .padding(.vertical, phone ? 6 : 8)
            if !line.isEmpty {
                HStack(alignment: phone ? .top : .center, spacing: 9) {
                    Orb(size: 13).padding(.top, phone ? 3 : 0)
                    Text(line).font(MiraTheme.Fonts.serifItalic(phone ? 14 : 16)).foregroundStyle(MiraTheme.accentInk)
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
                if let sky { SkyChip(sky: sky, minute: minute, short: false) }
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
            LineIcon(icon, size: 18).foregroundStyle(night ? Color(miraHex: "#6F64A8") : Color(miraHex: "#E6A23C"))
            if let t = sky.temperature {
                Text("\(t)°").font(MiraTheme.Fonts.serif(short ? 17 : 19)).foregroundStyle(MiraTheme.ink)
            }
            if !short, let d = sky.summary {
                Text(night && sky.symbol == .sun ? "Clear evening" : d)
            }
            if light != nil {
                Rectangle().fill(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.12)).frame(width: 1, height: 18)
                light
            }
        }
        .font(MiraTheme.Fonts.inter(short ? 12 : 13))
        .foregroundStyle(MiraTheme.sub)
        .lineLimit(1)
        .padding(.horizontal, short ? 12 : 18)
        .frame(height: short ? 38 : 44)
        .background(
            LinearGradient(colors: night ? [Color(red: 60 / 255, green: 58 / 255, blue: 110 / 255).opacity(0.16), Color(red: 92 / 255, green: 77 / 255, blue: 115 / 255).opacity(0.12)]
                                         : [Color(miraHex: "#EAF1FA"), Color(miraHex: "#FBF6EC"), Color(miraHex: "#FFF1DA")],
                           startPoint: UnitPoint(x: 0, y: 0.4), endPoint: UnitPoint(x: 1, y: 0.6)),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.04)))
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
}

/// The item editor with the lists it picks from.
struct EditorSheet: View {
    let target: EditorTarget
    @Environment(MiraSession.self) private var session

    var body: some View {
        let context = session.commands.context
        ItemEditor(target.mode,
                   projects: session.queries.projects().filter { $0.status != .done },
                   areas: (try? context.fetch(FetchDescriptor<Area>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [],
                   people: (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [])
    }
}
