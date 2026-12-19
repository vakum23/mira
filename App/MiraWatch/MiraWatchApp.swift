import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Mira on the Watch (prototype `/watch`): one crown-scrolled stack. Mira's nudge when one is due,
/// Now and next, To do, Next steps from focus projects, Habits as rings, and Capture by voice with
/// the mood face. It syncs the same store through iCloud on its own, so there is no phone link.
@main
struct MiraWatchApp: App {
    @State private var model = WatchModel()

    init() {
        MiraFonts.register()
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

/// The Watch's window onto the store.
@MainActor
@Observable
final class WatchModel {
    let commands = SharedStore.commands
    private(set) var revision = 0
    var queries: Queries { Queries(commands.context) }
    var today: LocalDay { commands.today() }
    /// Her week start, from the shared settings, so weekly rings match Today's.
    var weekStart: Weekday { Preferences.load(SharedStore.setting("MiraAppGroup").flatMap { UserDefaults(suiteName: $0) } ?? .standard).weekStart }

    var minuteNow: Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    func run(_ change: (Commands) throws -> Undo) {
        _ = try? change(commands)
        revision += 1
    }

    func refresh() { revision += 1 }
}

/// The Watch's colours: Ink, the dark theme, with Mira's amber.
enum WatchInk {
    static let accent = Color(red: 0xE9 / 255, green: 0xA8 / 255, blue: 0x4A / 255)
    static let card = Color(red: 0x1F / 255, green: 0x1D / 255, blue: 0x1B / 255)
    static let ink = Color(red: 0xF3 / 255, green: 0xEE / 255, blue: 0xE6 / 255)
    static let sub = Color(red: 0xB5 / 255, green: 0xAE / 255, blue: 0xA4 / 255)
    static let faint = Color(red: 0x5E / 255, green: 0x59 / 255, blue: 0x53 / 255)
    static let track = Color.white.opacity(0.12)

    static func serif(_ size: CGFloat) -> Font { .custom("Fraunces", size: size) }
    static func title(_ size: CGFloat) -> Font { .custom("Fraunces", size: size).italic().weight(.semibold) }
    static func hand(_ size: CGFloat) -> Font { .custom("Caveat", size: size).weight(.medium) }
    static func kicker() -> Font { .system(size: 12, weight: .bold).width(.expanded) }
}

struct WatchStack: View {
    @Environment(WatchModel.self) private var model
    @State private var later: Set<String> = []

    var body: some View {
        let _ = model.revision
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 10) {
                    NudgeCard(later: $later)
                    NowNextCard()
                    TodoCard().id("todo")
                    NextStepsCard().id("next")
                    HabitsCard().id("habits")
                    CaptureCard().id("capture")
                }
                .padding(.horizontal, 2)
            }
            .task {
                // Debug launch flag, for screenshots: -MiraWatchScroll habits
                if let id = UserDefaults.standard.string(forKey: "MiraWatchScroll") {
                    try? await Task.sleep(for: .milliseconds(600))
                    proxy.scrollTo(id, anchor: .top)
                }
            }
            // The Capture complication opens straight onto the mic.
            .onOpenURL { url in
                if url.host == "capture" { withAnimation { proxy.scrollTo("capture", anchor: .bottom) } }
            }
        }
        .background(Color.black)
        .onAppear { model.refresh() }
    }
}

/// A card on the stack.
struct WCard<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 6) { content() }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WatchInk.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct Kicker: View {
    let text: String
    var tint: Color = WatchInk.accent
    var body: some View { Text(text.uppercased()).font(WatchInk.kicker()).tracking(1.2).foregroundStyle(tint) }
}

/// Mira's reminder for something starting soon: Done or Later, right here.
struct NudgeCard: View {
    @Environment(WatchModel.self) private var model
    @Binding var later: Set<String>

    var body: some View {
        let today = model.today
        let minute = model.minuteNow
        let inputs = model.queries.nudgeInputs(today: today)
        let nudge = NudgePlanner.plan(today: today, minuteNow: minute - 1, settings: .standard,
                                      timed: inputs.timed, projects: [], anytime: [])
            .first { $0.day == today && $0.kind == .reminder && $0.minute <= minute + 30 && !later.contains($0.id) }
        if let nudge {
            WCard {
                HStack(spacing: 6) {
                    Orb(size: 14, breathes: false)
                    Text("Mira · \(Labels.time(minute: nudge.minute))").font(.system(size: 12, weight: .semibold)).foregroundStyle(WatchInk.sub)
                }
                Text(nudge.title).font(WatchInk.title(19)).foregroundStyle(WatchInk.ink)
                if !nudge.body.isEmpty { Text(nudge.body).font(WatchInk.hand(17)).foregroundStyle(WatchInk.accent) }
                HStack(spacing: 6) {
                    if nudge.offersActions, let entry = model.queries.entry(id: nudge.subjectID) {
                        Button { model.run { $0.toggleDone(entry, on: today) } } label: { Image(systemName: "checkmark") }
                            .tint(WatchInk.accent).accessibilityLabel("Done")
                    }
                    Button("Later") { later.insert(nudge.id) }
                }
                .buttonStyle(.bordered)
            }
        }
    }
}

/// What is on now, with the time left and a bar, and what comes next.
struct NowNextCard: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let minute = model.minuteNow
        let timed = model.queries.items(on: model.today)
            .filter { $0.startMinute != nil && !$0.isDone && $0.status == .open }
            .sorted { $0.startMinute! < $1.startMinute! }
        let now = timed.first { $0.startMinute! <= minute && $0.startMinute! + ($0.durationMinutes ?? 60) > minute }
        let next = timed.first { $0.startMinute! > minute }
        WCard {
            if let now {
                let start = now.startMinute!, length = now.durationMinutes ?? 60
                Kicker(text: "Now")
                Text(now.title).font(WatchInk.title(20)).foregroundStyle(WatchInk.ink).lineLimit(2)
                Text("\(start + length - minute < 60 ? "\(start + length - minute) min" : Labels.duration(minutes: start + length - minute)) left").font(WatchInk.hand(17)).foregroundStyle(WatchInk.accent)
                GeometryReader { g in
                    Capsule().fill(WatchInk.track)
                        .overlay(alignment: .leading) {
                            Capsule().fill(WatchInk.accent).frame(width: g.size.width * CGFloat(minute - start) / CGFloat(max(length, 1)))
                        }
                }
                .frame(height: 4)
            }
            if let next {
                Kicker(text: "Next", tint: now == nil ? WatchInk.accent : WatchInk.sub).padding(.top, now == nil ? 0 : 6)
                Text(next.title).font(WatchInk.title(now == nil ? 20 : 17)).foregroundStyle(WatchInk.ink).lineLimit(2)
                HStack(spacing: 4) {
                    Text("\(Labels.time(minute: next.startMinute!)) ·").font(.system(size: 13)).foregroundStyle(WatchInk.sub)
                    Text("in \(Labels.duration(minutes: next.startMinute! - minute))").font(WatchInk.hand(16)).foregroundStyle(WatchInk.accent)
                }
            } else if now == nil {
                Kicker(text: "Next")
                Text("Nothing else today").font(WatchInk.serif(15)).foregroundStyle(WatchInk.sub)
            }
        }
    }
}

/// The ring tick the Watch uses for tasks and next steps.
struct WCheck: View {
    let done: Bool
    var body: some View {
        ZStack {
            Circle().strokeBorder(done ? WatchInk.accent : WatchInk.faint, lineWidth: 1.8)
            if done {
                Circle().fill(WatchInk.accent).padding(3)
                Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(.black)
            }
        }
        .frame(width: 20, height: 20)
    }
}

struct TodoCard: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let tasks = model.queries.items(on: model.today).filter { $0.kind == .task && $0.status != .letGo }
        let open = tasks.filter { !$0.isDone }
        let done = tasks.count - open.count
        WCard {
            Kicker(text: "To do · \(open.count)")
            if tasks.isEmpty { Text("Nothing today").font(WatchInk.serif(15)).foregroundStyle(WatchInk.sub) }
            ForEach(open.prefix(6)) { item in
                Button { model.run { $0.toggleDone(item.entry, on: item.day) } } label: {
                    HStack(alignment: .top, spacing: 10) {
                        WCheck(done: false)
                        Text(item.title).font(WatchInk.serif(15)).foregroundStyle(WatchInk.ink).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, 2)
            }
            if done > 0 { Text("\(done) done").font(.system(size: 13)).foregroundStyle(WatchInk.sub) }
        }
        .sensoryFeedback(.success, trigger: done)
    }
}

/// The next task of each project in focus.
struct NextStepsCard: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let steps = model.queries.projects().filter { $0.isFocus }.compactMap { p in model.queries.nextTask(of: p).map { (p, $0) } }
        if !steps.isEmpty {
            WCard {
                Kicker(text: "Next steps")
                ForEach(steps.prefix(3), id: \.1.id) { project, task in
                    Button { model.run { $0.toggleDone(task, on: model.today) } } label: {
                        HStack(alignment: .top, spacing: 10) {
                            WCheck(done: false)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(task.title).font(WatchInk.serif(16)).foregroundStyle(WatchInk.ink).multilineTextAlignment(.leading)
                                Text(project.title).font(WatchInk.serif(13)).foregroundStyle(WatchInk.sub)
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

/// Today's habits as rings; tap one to log it.
struct HabitsCard: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let today = model.today
        // The same habits and week as Today and the widgets (one query, her week start).
        let habits = model.queries.habitsDue(on: today)
        let weekStart = model.weekStart
        let stats = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, model.queries.stats(for: $0, today: today, weekStart: weekStart)) })
        let done = habits.filter { stats[$0.id]?.isDoneToday == true }.count
        if !habits.isEmpty {
            WCard {
                Kicker(text: "Habits · \(done) of \(habits.count)")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 8) {
                    ForEach(habits) { h in
                        let st = stats[h.id]
                        let value = st?.progress ?? 0
                        let isDone = st?.isDoneToday == true
                        Button { if h.source == .manual { model.run { $0.log(h, on: today, value: h.rhythm.quickStep) } } } label: {
                            VStack(spacing: 3) {
                                ZStack {
                                    Circle().stroke(WatchInk.track, lineWidth: 3.5)
                                    Circle().trim(from: 0, to: min(value, 1))
                                        .stroke(isDone ? Color.white : WatchInk.ink, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                                        .rotationEffect(.degrees(-90))
                                    if isDone {
                                        Circle().fill(Color.white).padding(5)
                                        Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy)).foregroundStyle(.black)
                                    }
                                }
                                .frame(width: 34, height: 34)
                                .animation(.spring(response: 0.4, dampingFraction: 0.7), value: value)
                                Text(h.title.split(separator: " ").first.map(String.init) ?? h.title)
                                    .font(.system(size: 11)).foregroundStyle(WatchInk.ink).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(h.title)
                        .accessibilityValue(isDone ? "Done" : "Not done")
                    }
                }
                .sensoryFeedback(.success, trigger: done)
            }
        }
    }
}

/// Say a line (it waits in Inbox), or set today's mood.
struct CaptureCard: View {
    @Environment(WatchModel.self) private var model
    @State private var saved = false
    @State private var moodOpen = false

    var body: some View {
        let mood = model.queries.trackers().first { $0.kind == .mood }
        let todayMood = mood.flatMap { t in Mood.forLabel(t.logs?.last { $0.dayISO == model.today.iso && $0.deletedAt == nil }?.label) }
        WCard {
            VStack(spacing: 8) {
                TextFieldLink(prompt: Text("Say it")) {
                    ZStack {
                        Orb(size: 64, breathes: true)
                        LineIcon(.mic, size: 22).foregroundStyle(Color(red: 0x5A / 255, green: 0x3A / 255, blue: 0x12 / 255))
                    }
                } onSubmit: { text in
                    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty else { return }
                    model.run { try $0.add(EntryDraft(title: t, state: .inbox)).1 }
                    saved = true
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add by voice")
                Text(saved ? "In your Inbox" : "Tap to add by voice").font(.system(size: 13))
                    .foregroundStyle(saved ? WatchInk.accent : WatchInk.sub)
                if mood != nil {
                    Button { moodOpen = true } label: {
                        HStack(spacing: 8) {
                            MoodFace(todayMood ?? Mood.named("calm")!, size: 28, floats: false).opacity(todayMood == nil ? 0.6 : 1)
                            Text(todayMood?.label ?? "Mood").font(.system(size: 14)).foregroundStyle(WatchInk.ink)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(Color.white.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .sensoryFeedback(.success, trigger: saved)
        .sheet(isPresented: $moodOpen) {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                    ForEach(Mood.all) { m in
                        Button {
                            if let mood { model.run { $0.log(mood, on: model.today, value: m.score, label: m.id) } }
                            moodOpen = false
                        } label: {
                            VStack(spacing: 2) {
                                MoodFace(m, size: 38, floats: false)
                                Text(m.label).font(.system(size: 10)).foregroundStyle(WatchInk.ink).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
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
            club.isFocus = true
            _ = try? c.add(EntryDraft(kind: .task, title: "visit three venues", isAnytime: true, project: club))
        }
        if let (trip, _) = try? c.addProject(title: "Puerto Rico trip") {
            trip.isFocus = true
            _ = try? c.add(EntryDraft(kind: .task, title: "confirm puerto rico airbnb", isAnytime: true, project: trip))
        }
        for h in ["spanish", "vitamins", "bible study", "walk", "reading", "practice"] {
            if let (habit, _) = try? c.addHabit(title: h, rhythm: .daily), h == "vitamins" { _ = c.log(habit, on: today) }
        }
        try? c.context.save()
    }
}
#endif
