import SwiftUI
#if os(iOS)
import BackgroundTasks
#endif
import WidgetKit
import SwiftData
import MiraCore
import MiraModel
import MiraDesign
import MiraDomain
import MiraServices
import MiraFeatures
import MiraPreviewData

@main
struct MiraApp: App {
    private let container: ModelContainer
    @State private var session: MiraSession
    @State private var connections: Connections
    @Environment(\.scenePhase) private var scenePhase
    /// Hears the store change outside the app's own commands: a widget button, Siri, or an
    /// iCloud import from another device. Each refreshes the screens and replans the nudges.
    @State private var storeListener: StoreChanges.Listener?
    static let refreshTask = "app.mira.nudges"

    init() {
        MiraFonts.register()
        #if DEBUG
        #if os(iOS)
        // -MiraInkBench YES: write sample lines as ink, read them every way, log the scores.
        if UserDefaults.standard.bool(forKey: "MiraInkBench") {
            Task { @MainActor in
                let report = await InkBench.run()
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("inkbench.txt")
                try? report.write(to: url, atomically: true, encoding: .utf8)
                NSLog("MiraInkBench done: %@", url.path)
            }
        }
        #endif
        // -MiraInitCloudKitSchema YES: push the record types to CloudKit Development, then carry on.
        if UserDefaults.standard.bool(forKey: "MiraInitCloudKitSchema"), let id = SharedStore.setting("MiraCloudKitContainer") {
            do {
                try CloudKitSchema.initialize(containerID: id)
                NSLog("MiraCloudKitSchema: initialized %@", id)
            } catch {
                NSLog("MiraCloudKitSchema: failed %@", String(describing: error))
            }
        }
        // Run with -MiraPreviewWorld YES (in the scheme, off by default) to open on the
        // prototype's world, pinned to Thu Dec 17 at 2:20 PM, in memory only.
        // -MiraKeepSampleDay YES turns it on for good (Settings > Data turns it off), so a
        // device install opens on the sample day from the Home Screen too.
        if UserDefaults.standard.bool(forKey: "MiraKeepSampleDay") {
            UserDefaults.standard.set(true, forKey: "MiraPreviewWorld")
        }
        if UserDefaults.standard.bool(forKey: "MiraPreviewWorld") {
            let container = PreviewWorld.makeContainer()
            self.container = container
            // Its own settings store, so the sample day never writes into her real preferences.
            let sampleDefaults = UserDefaults(suiteName: "app.mira.sampleDay") ?? .standard
            let session = MiraSession(context: container.mainContext, today: { PreviewWorld.today },
                                      minuteNow: { 14 * 60 + 20 }, defaults: sampleDefaults)
            session.onSampleDay = UserDefaults.standard.bool(forKey: "MiraKeepSampleDay")
            self._session = State(initialValue: session)
            let preview = PreviewWorld.connections()
            // The sample day's calendars start on, so its week shows; switches still work.
            preview.useCalendarChoices(shown: { [queries = session.queries] in queries.shownCalendarIDs() },
                                       seen: { [commands = session.commands] in commands.adoptCalendars($0.map(\.seen), startOn: true) })
            self._connections = State(initialValue: preview)
            // -MiraShowWelcome YES opens on the welcome steps instead, for testing them.
            session.preferences.finishedOnboarding = !UserDefaults.standard.bool(forKey: "MiraShowWelcome")
            // The prototype's sample person.
            if session.preferences.name == nil { session.preferences.name = "Sam" }
            // -MiraNoName YES: a first welcome with no name yet, for testing that it's asked.
            if UserDefaults.standard.bool(forKey: "MiraNoName") { session.preferences.name = nil }
            if let name = UserDefaults.standard.string(forKey: "MiraName") { session.preferences.name = name }
            return
        }
        #endif
        let container = Self.makeStore()
        self.container = container
        let session = MiraSession(context: container.mainContext)
        session.storeProblem = SharedStore.opening.problem
        self._session = State(initialValue: session)
        let connections = Self.makeConnections(session)
        connections.useCalendarChoices(shown: { [queries = session.queries] in queries.shownCalendarIDs() },
                                       seen: { [commands = session.commands] in commands.adoptCalendars($0.map(\.seen)) })
        // Her own Claude key, when it's on in Settings › AI (Design/feedback/smarter-mira.md).
        session.cloudMaker = { [claude = connections.claude] p in
            claude.helper(enabled: p.claudeKeyOn, readsNotes: p.askReadsNotes, readsPeople: p.askReadsPeople)
        }
        self._connections = State(initialValue: connections)
    }

    /// The real device services. Each asks for access only when the user turns it on.
    private static func makeConnections(_ session: MiraSession) -> Connections {
        let scheduler = LocalNudgeScheduler()
        let nudges = NudgeCoordinator(commands: session.commands, scheduler: scheduler, minuteNow: session.minuteNow)
        scheduler.onAction = { action, subject, kind, _ in
            if let undo = nudges.handle(action, subjectID: subject, kind: kind) { session.show(undo) }
            // "Good morning" and "Close out the day" open Today with the card's line ready to write.
            if action == .open, kind == .startDay || kind == .closeOut {
                Place.open(.today)
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(600))
                    NotificationCenter.default.post(name: .miraFocusRitual, object: nil)
                }
            }
        }
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "MiraNudgePreview") { Task { await scheduler.previewEveryKind() } }
        #endif
        return Connections(calendar: EventKitCalendarSource(), health: HealthKitSource(), nudges: nudges, sky: WeatherSkySource())
    }

    /// The real store, shared with widgets and intents, synced through iCloud when the build turns sync on.
    private static func makeStore() -> ModelContainer { SharedStore.container }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(connections)
                .modelContainer(container)
                .onChange(of: session.revision) { replan() }
                .task {
                    if storeListener == nil { storeListener = StoreChanges.observe { [session] in session.changed() } }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            // Coming back: what a widget or another device changed meanwhile shows at once
            // (changed() refetches the screens, replans the nudges and reloads the widgets).
            if phase == .active { session.changed(); connections.refresh(); Task { await connections.refreshHealth() } }
            #if os(iOS)
            if phase == .background { scheduleRefresh() }
            #endif
        }
        #if os(iOS)
        .backgroundTask(.appRefresh(Self.refreshTask)) {
            await connections.nudges?.replan()
            await scheduleRefresh()
        }
        #endif
        #if os(macOS)
        .defaultSize(width: 1280, height: 820)
        // Mira draws its own title bar: wordmark, places, search, Inbox, Add.
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Go") {
                Button("Notebook") { Place.open(.notebook) }.keyboardShortcut("0", modifiers: .command)
                ForEach(Array(Place.bar.enumerated()), id: \.offset) { i, p in
                    Button(p.menuTitle) { Place.open(p) }
                        .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                }
                Divider()
                Button("Search") { Place.open(.search) }.keyboardShortcut("k", modifiers: .command)
                Button("Inbox") { Place.open(.inbox) }.keyboardShortcut("i", modifiers: [.command, .shift])
                Button("Settings…") { Place.open(.settings) }.keyboardShortcut(",", modifiers: .command)
            }
        }
        #endif
    }

    /// Plans nudges again after a change. Cheap: the planner is pure and the scheduler
    /// only swaps what differs.
    private func replan() {
        Task { await connections.nudges?.replan() }
        WidgetCenter.shared.reloadAllTimelines()
    }

    #if os(iOS)
    private func scheduleRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTask)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
    #endif
}
