import SwiftUI
import SwiftData
import WatchKit
import WidgetKit
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Mira on the Watch (prototype `/watch`): one crown-scrolled stack. Mira's nudge when one is due,
/// Now and next, To do, Next steps from focus projects, Habits as rings, and Capture by voice with
/// the mood face.
///
/// Data reaches the Watch through iCloud: the Watch app syncs the same store on its own (CloudKit,
/// with push, so a change on the phone arrives while the app is closed and reloads the watch
/// face). There's no WatchConnectivity link. The complications read the store without iCloud
/// and never migrate it; this app alone does (SharedStore).
@main
struct MiraWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchDelegate.self) private var delegate
    @State private var model = WatchModel()

    init() {
        MiraFonts.register()
        // Her accent from Settings › Themes, as on the phone.
        Preferences.load().applyPalette()
        #if DEBUG
        WatchSample.seedIfAsked()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            WatchStack()
                .environment(model)
        }
    }
}

/// Registers for iCloud's pushes, so changes from the phone come in while the app is closed.
final class WatchDelegate: NSObject, WKApplicationDelegate {
    func applicationDidFinishLaunching() {
        WKApplication.shared().registerForRemoteNotifications()
    }

    func didReceiveRemoteNotification(_ userInfo: [AnyHashable: Any]) async -> WKBackgroundFetchResult {
        // The store's own iCloud mirror imports the change; the watch face reads it again.
        WidgetCenter.shared.reloadAllTimelines()
        return .newData
    }
}

/// The Watch's window onto the store: one snapshot per refresh, a toast for each change, and the
/// last change's Undo kept (strongly) for as long as the toast shows.
@MainActor
@Observable
final class WatchModel {
    let commands = SharedStore.commands
    private(set) var day: WatchDay
    /// Mira's reminder due now, from the same plan as the phone's notifications (A4).
    private(set) var nudge: PlannedNudge?
    /// What the last tap did ("Done", "Logged"), shown for a moment.
    private(set) var toast: String?
    /// The last change's Undo, on the toast's button (Q29).
    private(set) var lastUndo: Undo?
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored private var listener: StoreChanges.Listener?

    var queries: Queries { Queries(commands.context) }
    var today: LocalDay { commands.today() }

    /// The phone's "Not syncing" line, when the Watch has only its own copy (A6).
    var syncLine: String? {
        let problem = SharedStore.opening.problem
        if problem == nil && SharedStore.options.cloudKitContainer != nil { return nil }
        return SyncState.thisDeviceOnly.words
    }

    init() {
        day = WatchDay(day: SharedStore.commands.today(), minute: WatchWords.minute(of: Date()))
        refresh()
        listener = StoreChanges.observe { [weak self] in self?.refresh(reloadFace: true) }
    }

    /// Reads the store again for now. After a change from elsewhere, the watch face reloads too.
    func refresh(reloadFace: Bool = false) {
        let prefs = Preferences.load()
        let minute = WatchWords.minute(of: Date())
        day = WatchDay.read(queries, day: today, minute: minute, weekStart: prefs.weekStart)
        let today = day.day
        nudge = queries.plannedNudges(today: today, minuteNow: max(0, minute - 60), preferences: prefs)
            .filter { $0.day == today && $0.kind == .reminder && $0.minute <= minute && !WatchLater.isSnoozed($0.id) }
            .last
        if reloadFace { WidgetCenter.shared.reloadAllTimelines() }
    }

    /// Runs a command, shows what it did, and keeps its Undo. An error says so instead of
    /// looking like success.
    @discardableResult
    func run(_ said: String? = nil, _ change: (Commands) throws -> Undo?) -> Bool {
        do {
            guard let undo = try change(commands) else { return false }
            if commands.context.hasChanges { try commands.context.save() }
            lastUndo = undo
            show(said ?? undo.message)
            refresh(reloadFace: true)
            return true
        } catch DomainError.emptyTitle {
            lastUndo = nil
            show("Nothing to add")
        } catch {
            lastUndo = nil
            show("Couldn't save that")
        }
        refresh()
        return false
    }

    /// Takes the last change back, from the toast.
    func undoLast() {
        guard let undo = lastUndo else { return }
        lastUndo = nil
        do {
            try undo.revert()
            if commands.context.hasChanges { try commands.context.save() }
            show("Undone")
        } catch {
            show("Couldn't undo that")
        }
        refresh(reloadFace: true)
    }

    func show(_ line: String) {
        toastTask?.cancel()
        toast = line
        // Long enough to reach Undo when there is one.
        let seconds = lastUndo == nil ? 2 : 5
        toastTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.toast = nil
            self?.lastUndo = nil
        }
    }
}

/// The Watch's type: Mira's fonts, each scaling with the Watch's text size (U9).
enum WatchType {
    static func serif(_ size: CGFloat) -> Font { MiraTheme.Fonts.serif(size) }
    static func title(_ size: CGFloat) -> Font { MiraTheme.Fonts.serifItalic(size).weight(.semibold) }
    static func hand(_ size: CGFloat) -> Font { MiraTheme.Fonts.hand(size) }
    /// The small sans lines (prototype `w-s`: 11.5 px).
    static func sans(_ size: CGFloat = 13) -> Font { MiraTheme.Fonts.inter(size) }
    /// Kickers (prototype: Inter 700 10 px, .12em).
    static let kicker = MiraTheme.Fonts.inter(11).weight(.bold)
}

struct WatchStack: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollViewReader { proxy in
            // A minute tick, so "40 min left", the bar, Now → Next, the nudge and "today" after
            // midnight stay true while the app is open (U1).
            TimelineView(.everyMinute) { context in
                ScrollView {
                    VStack(spacing: 10) {
                        if let line = model.syncLine {
                            Text(line).font(WatchType.sans(12)).foregroundStyle(MiraTheme.sub)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
                        }
                        NudgeCard()
                        NowNextCard()
                        TodoCard().id("todo")
                        NextStepsCard().id("next")
                        HabitsCard().id("habits")
                        CaptureCard().id("capture")
                    }
                    .padding(.horizontal, 2)
                }
                .task(id: WatchWords.minute(of: context.date)) { model.refresh() }
            }
            .task {
                // Debug launch flag, for screenshots: -MiraWatchScroll habits
                if let id = UserDefaults.standard.string(forKey: "MiraWatchScroll") {
                    try? await Task.sleep(for: .milliseconds(600))
                    proxy.scrollTo(id, anchor: .top)
                }
            }
            // A complication opens its card: Capture, Tasks left, Habit rings.
            .onOpenURL { url in
                guard let host = url.host() else { return }
                let card = ["capture": "capture", "tasks": "todo", "habits": "habits"][host]
                if let card { withAnimation { proxy.scrollTo(card, anchor: host == "capture" ? .bottom : .top) } }
            }
        }
        .background(Color.black)
        .overlay(alignment: .bottom) {
            if let toast = model.toast {
                HStack(spacing: 8) {
                    Text(toast).foregroundStyle(MiraTheme.ink).lineLimit(2)
                        .accessibilityAddTraits(.updatesFrequently)
                    if model.lastUndo != nil {
                        Button { model.undoLast() } label: {
                            Text("Undo").foregroundStyle(MiraTheme.accent).lineLimit(1).fixedSize()
                                .padding(.vertical, 7).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .font(WatchType.sans(13).weight(.semibold))
                .padding(.horizontal, 12).frame(minHeight: 34)
                .background(MiraTheme.Watch.card, in: Capsule())
                .overlay(Capsule().strokeBorder(MiraTheme.line, lineWidth: 1))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: model.toast)
        .onChange(of: scenePhase) { _, phase in if phase == .active { model.refresh() } }
    }
}

/// A card on the stack.
struct WCard<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 6) { content() }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.Watch.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct Kicker: View {
    let text: String
    var tint: Color = MiraTheme.accent
    var body: some View { Text(text.uppercased()).font(WatchType.kicker).tracking(1.2).foregroundStyle(tint).lineLimit(1) }
}

/// Snoozed Watch nudges ("Later"): back in an hour, kept in the shared settings so the card
/// doesn't return when the app opens again (U6).
enum WatchLater {
    static let key = "mira.watchLater"

    static func isSnoozed(_ id: String, now: Date = Date()) -> Bool {
        guard let until = MiraDefaults.shared.dictionary(forKey: key)?[id] as? Double else { return false }
        return now.timeIntervalSince1970 < until
    }

    static func snooze(_ id: String, now: Date = Date()) {
        var kept = (MiraDefaults.shared.dictionary(forKey: key) as? [String: Double]) ?? [:]
        kept = kept.filter { $0.value > now.timeIntervalSince1970 }
        kept[id] = now.addingTimeInterval(3600).timeIntervalSince1970
        MiraDefaults.shared.set(kept, forKey: key)
    }
}

/// Mira's reminder that is due now, from the same plan as the phone's notifications (her nudge
/// settings and quiet hours): Done, Later (an hour) or Tomorrow, right here.
struct NudgeCard: View {
    @Environment(WatchModel.self) private var model
    @State private var said: String?

    var body: some View {
        let today = model.day.day
        let minute = model.day.minute
        if let said {
            nudgeShell { Text(said).font(WatchType.title(17)).foregroundStyle(MiraTheme.ink) }
        } else if let nudge = model.nudge {
            nudgeShell {
                HStack(spacing: 6) {
                    Orb(size: 12, breathes: false)
                    Text("Mira · \(Labels.time(minute: nudge.minute))".uppercased())
                        .font(WatchType.kicker).tracking(1.2).foregroundStyle(MiraTheme.accent)
                        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                }
                Text(nudge.title).font(WatchType.title(19)).foregroundStyle(MiraTheme.ink)
                if !nudge.body.isEmpty { Text(nudge.body).font(WatchType.sans(13)).foregroundStyle(MiraTheme.sub) }
                HStack(spacing: 6) {
                    let entry = nudge.offersActions ? model.queries.entry(id: nudge.subjectID) : nil
                    if let entry {
                        round("checkmark", "Done", amber: true) {
                            if model.run("Done", { $0.toggleDone(entry, on: entry.isRepeating ? today : nil) }) { confirm("Done") }
                        }
                    }
                    round("clock", "Later") {
                        WatchLater.snooze(nudge.id)
                        let back = Labels.time(minute: min(minute + 60, 24 * 60 - 1))
                        confirm("Back at \(back)")
                    }
                    if let entry {
                        round("chevron.right", "Tomorrow") {
                            let moved = model.run("Moved to tomorrow") {
                                $0.move(entry, to: .day(today.adding(days: 1)), scope: entry.isRepeating ? .thisDayOnly : .everyTime,
                                        from: entry.isRepeating ? today : nil)
                            }
                            if moved { confirm("Moved to tomorrow") }
                        }
                    }
                }
            }
        }
    }

    /// The prototype's nudge: an amber gradient with a thin amber line inside.
    private func nudgeShell<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) { content() }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [MiraTheme.Watch.nudgeTop, MiraTheme.Watch.nudgeBottom], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(MiraTheme.accent.opacity(0.35), lineWidth: 1))
    }

    /// Three equal round buttons: ✓ amber with dark ink, Later and › on soft white.
    private func round(_ symbol: String, _ label: String, amber: Bool = false, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Image(systemName: symbol).font(.body.weight(.bold))
                .foregroundStyle(amber ? MiraTheme.Watch.onAccent : MiraTheme.ink)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(amber ? MiraTheme.accent : Color.white.opacity(0.14), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// The card says what happened for about two seconds, then goes.
    private func confirm(_ line: String) {
        said = line
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            said = nil
            model.refresh()
        }
    }
}

/// What is on now, with the time left and a bar, and what comes next.
struct NowNextCard: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let d = model.day
        WCard {
            if let now = d.now, let left = d.nowLeft {
                Kicker(text: "Now")
                Text(now.title).font(WatchType.title(20)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                Text("\(WatchWords.span(left)) left").font(WatchType.hand(17)).foregroundStyle(MiraTheme.accent)
                    .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                GeometryReader { g in
                    Capsule().fill(MiraTheme.line)
                        .overlay(alignment: .leading) {
                            Capsule().fill(MiraTheme.accent).frame(width: g.size.width * CGFloat(d.minute - now.start) / CGFloat(max(now.length, 1)))
                        }
                }
                .frame(height: 4)
            }
            if let next = d.next {
                Kicker(text: "Next", tint: d.now == nil ? MiraTheme.accent : MiraTheme.sub).padding(.top, d.now == nil ? 0 : 6)
                Text(next.title).font(WatchType.title(d.now == nil ? 20 : 17)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                HStack(spacing: 4) {
                    Text("\(Labels.time(minute: next.start)) ·").font(WatchType.sans(13)).foregroundStyle(MiraTheme.sub)
                        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    Text("in \(WatchWords.span(next.start - d.minute))").font(WatchType.hand(16)).foregroundStyle(MiraTheme.accent)
                        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                }
            } else if d.now == nil {
                Kicker(text: "Next")
                // Only Mira's own things reach the Watch, not calendar events (build 14, 3.18).
                Text(WatchNextWords.nothingElse).font(WatchType.sans(13)).foregroundStyle(MiraTheme.sub)
            }
        }
    }
}

/// The box the Watch uses for tasks and next steps: a rounded square (build 13: squares are
/// tasks, circles are habits).
struct WCheck: View {
    let done: Bool
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(done ? MiraTheme.accent : MiraTheme.faint, lineWidth: 1.8)
            if done {
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(MiraTheme.accent).padding(3)
                Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(.black)
            }
        }
        .frame(width: 20, height: 20)
    }
}

struct TodoCard: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let d = model.day
        WCard {
            Kicker(text: "To do · \(d.open.count)")
            if d.open.isEmpty { Text("All done").font(WatchType.sans(13)).foregroundStyle(MiraTheme.sub) }
            ForEach(d.open.prefix(6)) { item in
                Button { model.run("Done") { $0.toggleDone(item.entry, on: item.day) } } label: {
                    HStack(alignment: .top, spacing: 10) {
                        WCheck(done: false)
                        Text(item.title.emojiSpaced).font(WatchType.serif(15)).foregroundStyle(MiraTheme.ink).multilineTextAlignment(.leading)
                        // A repeating task has the same check; its ↻ is a badge (this day only).
                        if item.isOccurrence { RepeatMark().padding(.top, 4) }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, 2)
            }
            if d.doneCount > 0 { Text("\(d.doneCount) done").font(WatchType.sans(13)).foregroundStyle(MiraTheme.sub) }
        }
        .sensoryFeedback(.success, trigger: d.doneCount)
    }
}

/// The next task of each project in focus, unless it's already on To do.
struct NextStepsCard: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let steps = model.day.steps
        if !steps.isEmpty {
            WCard {
                Kicker(text: "Next steps")
                ForEach(steps.prefix(3), id: \.task.id) { step in
                    Button { model.run("Done") { $0.toggleDone(step.task, on: model.day.day) } } label: {
                        HStack(alignment: .top, spacing: 10) {
                            WCheck(done: false)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(step.task.title).font(WatchType.serif(16)).foregroundStyle(MiraTheme.ink).multilineTextAlignment(.leading)
                                Text(step.project).font(WatchType.sans(11.5)).foregroundStyle(MiraTheme.sub)
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Today's habits as rings; tap one to log it, as on Today. A habit read from Apple Health is
/// shown, not a button.
struct HabitsCard: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let d = model.day
        if !d.habits.isEmpty {
            WCard {
                Kicker(text: "Habits · \(d.habitsDone) of \(d.habits.count)")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 8) {
                    ForEach(d.habits) { ring in
                        let h = ring.habit
                        if h.source == .manual {
                            Button { model.run { $0.tap(h, on: d.day) } } label: { face(ring) }
                                .buttonStyle(.plain)
                                .accessibilityLabel(h.title)
                                .accessibilityValue(ring.stats.isDoneToday ? "Done" : "Not done")
                        } else {
                            face(ring)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(h.title)
                                .accessibilityValue("\(ring.stats.isDoneToday ? "Done" : "Not done"), from Apple Health")
                        }
                    }
                }
                .sensoryFeedback(.success, trigger: d.habitsDone)
            }
        }
    }

    private func face(_ ring: WatchDay.HabitRing) -> some View {
        let value = ring.stats.progress
        let isDone = ring.stats.isDoneToday
        return VStack(spacing: 3) {
            ZStack {
                Circle().stroke(MiraTheme.line, lineWidth: 3.5)
                Circle().trim(from: 0, to: min(value, 1))
                    .stroke(isDone ? Color.white : MiraTheme.ink, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if isDone {
                    Circle().fill(Color.white).padding(5)
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundStyle(.black)
                }
            }
            .frame(width: 34, height: 34)
            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: value)
            // The whole name, on two lines: "Drink water" was "Drink" (build 14, 3.18).
            Text(ring.habit.title)
                .font(WatchType.sans(11)).foregroundStyle(MiraTheme.ink)
                .lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// "Mira heard" (Q27, prototype's voice capture): what was said, as the things it will become,
/// then "File 2 items" or "Say it again".
struct HeardScreen: View {
    let things: [HeardThing]
    let file: () -> Void
    let again: (String) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Kicker(text: "Mira heard")
                ForEach(things) { t in
                    HStack(alignment: .top, spacing: 8) {
                        KindGlyph(GuessChip.glyph(for: t.guess), size: 10).foregroundStyle(MiraTheme.ink).padding(.top, 4)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(t.title.emojiSpaced).font(WatchType.serif(15)).foregroundStyle(MiraTheme.ink)
                            Text(t.guess).font(WatchType.sans(11.5)).foregroundStyle(MiraTheme.sub)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(10)
                    .background(MiraTheme.Watch.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityElement(children: .combine)
                }
                Button(action: file) {
                    Text(things.count == 1 ? "File 1 item" : "File \(things.count) items")
                        .font(WatchType.sans(14).weight(.semibold)).foregroundStyle(MiraTheme.Watch.onAccent)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(MiraTheme.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                TextFieldLink(prompt: Text("Say it")) {
                    Text("Say it again").font(WatchType.sans(14)).foregroundStyle(MiraTheme.ink)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(Color.white.opacity(0.14), in: Capsule())
                } onSubmit: { again($0) }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Say a line and check what Mira heard before it's filed, or set today's mood.
struct CaptureCard: View {
    @Environment(WatchModel.self) private var model
    /// Counts captures, so each one gets its haptic, not just the first (U4).
    @State private var saves = 0
    @State private var heard: [HeardThing] = []
    @State private var heardOpen = false
    @State private var moodOpen = false

    var body: some View {
        let mood = model.day.mood
        let todayMood = Mood.forLabel(model.day.todayMood)
        WCard {
            VStack(spacing: 8) {
                // watchOS has no one-tap dictation API: TextFieldLink opens the input, mic first.
                TextFieldLink(prompt: Text("Say it")) {
                    ZStack {
                        Orb(size: 64, breathes: true)
                        LineIcon(.mic, size: 22).foregroundStyle(MiraTheme.Watch.onAccent)
                    }
                } onSubmit: { hear($0) }
                .buttonStyle(.plain)
                .accessibilityLabel("Add by voice")
                Text("Tap to add by voice").font(WatchType.sans(13)).foregroundStyle(MiraTheme.sub)
                if mood != nil {
                    Button { moodOpen = true } label: {
                        HStack(spacing: 8) {
                            MoodFace(todayMood ?? Mood.named("calm")!, size: 28, floats: false).opacity(todayMood == nil ? 0.6 : 1)
                            Text(todayMood?.label ?? "Mood").font(WatchType.sans(14)).foregroundStyle(MiraTheme.ink)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(Color.white.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .sensoryFeedback(.success, trigger: saves)
        .sheet(isPresented: $heardOpen) {
            HeardScreen(things: heard, file: {
                if model.run(nil, { $0.file(heard: heard) }) { saves += 1 }
                heardOpen = false
            }, again: { hear($0) })
        }
        .sheet(isPresented: $moodOpen) {
            // The phone's mood sheet: a title, today's face marked, and a line once picked (D5).
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text("How are you feeling?").font(WatchType.title(18)).foregroundStyle(MiraTheme.ink)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                        ForEach(Mood.all) { m in
                            let current = m.id == todayMood?.id
                            Button {
                                if let mood { model.run("Mood logged · \(m.label)") { $0.log(mood, on: model.day.day, value: m.score, label: m.id) } }
                                moodOpen = false
                            } label: {
                                VStack(spacing: 2) {
                                    MoodFace(m, size: 38, floats: false)
                                    Text(m.label).font(WatchType.sans(10).weight(current ? .semibold : .regular))
                                        .foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.8)
                                }
                                .padding(4)
                                .background(current ? MiraTheme.accentSoft : .clear, in: RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(current ? .isSelected : [])
                        }
                    }
                }
            }
        }
    }

    /// Reads what was said and shows it. Nothing is added until she files it.
    private func hear(_ text: String) {
        let things = model.queries.heard(text, today: model.today)
        guard !things.isEmpty else { return }
        heard = things
        heardOpen = true
    }
}

#if DEBUG
/// Simulator screenshots only (-MiraWatchSample YES on an empty store): a day like the prototype's,
/// set around the current time, made through the same commands as the app.
@MainActor
enum WatchSample {
    static func seedIfAsked() {
        guard UserDefaults.standard.bool(forKey: "MiraWatchSample") else { return }
        let c = SharedStore.commands
        let q = Queries(c.context)
        guard q.habits().isEmpty else { return }
        let today = c.today()
        let comps = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let now = (comps.hour ?? 14) * 60 + (comps.minute ?? 20)
        _ = try? c.add(EntryDraft(kind: .event, title: "design review", day: today, startMinute: now - 20, durationMinutes: 60))
        _ = try? c.add(EntryDraft(kind: .event, title: "sprint planning", day: today, startMinute: now + 100, durationMinutes: 60))
        for t in ["cat food for nebula", "venue shortlist", "wedding guest dress", "mistakes log template", "draft ch 7"] {
            _ = try? c.add(EntryDraft(kind: .task, title: t, day: today))
        }
        if let (done, _) = try? c.add(EntryDraft(kind: .task, title: "text zoya re: co-host", day: today)) { _ = c.toggleDone(done, on: today) }
        if let (club, _) = try? c.addProject(title: "social club") {
            _ = c.setFocus(club, true)
            _ = try? c.add(EntryDraft(kind: .task, title: "visit three venues", isAnytime: true, project: club))
        }
        if let (trip, _) = try? c.addProject(title: "Puerto Rico trip") {
            _ = c.setFocus(trip, true)
            _ = try? c.add(EntryDraft(kind: .task, title: "confirm puerto rico airbnb", isAnytime: true, project: trip))
        }
        for h in ["spanish", "vitamins", "bible study", "walk", "reading", "practice"] {
            if let (habit, _) = try? c.addHabit(title: h, rhythm: .daily), h == "vitamins" { _ = c.log(habit, on: today) }
        }
        try? c.context.save()
    }
}
#endif
