import SwiftUI
import BackgroundTasks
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
    static let refreshTask = "app.mira.nudges"

    init() {
        MiraFonts.register()
        #if DEBUG
        // Run with -MiraPreviewWorld YES (in the scheme, off by default) to open on the
        // prototype's world, pinned to Thu Dec 17 at 2:20 PM, in memory only.
        if UserDefaults.standard.bool(forKey: "MiraPreviewWorld") {
            let container = PreviewWorld.makeContainer()
            self.container = container
            let session = MiraSession(context: container.mainContext, today: { PreviewWorld.today },
                                      minuteNow: { 14 * 60 + 20 })
            self._session = State(initialValue: session)
            self._connections = State(initialValue: PreviewWorld.connections())
            session.preferences.finishedOnboarding = true
            return
        }
        #endif
        let container = Self.makeStore()
        self.container = container
        let session = MiraSession(context: container.mainContext)
        self._session = State(initialValue: session)
        self._connections = State(initialValue: Self.makeConnections(session))
    }

    /// The real device services. Each asks for access only when the user turns it on.
    private static func makeConnections(_ session: MiraSession) -> Connections {
        let scheduler = LocalNudgeScheduler()
        let nudges = NudgeCoordinator(commands: session.commands, scheduler: scheduler, minuteNow: session.minuteNow)
        scheduler.onAction = { action, subject, kind, _ in
            if let undo = nudges.handle(action, subjectID: subject, kind: kind) { session.show(undo) }
        }
        return Connections(calendar: EventKitCalendarSource(), health: HealthKitSource(), nudges: nudges)
    }

    /// The real store, synced through iCloud when the build turns sync on.
    /// If the synced store can't open, Mira still opens on this device's copy.
    private static func makeStore() -> ModelContainer {
        let info = Bundle.main.infoDictionary ?? [:]
        func setting(_ key: String) -> String? {
            guard let v = info[key] as? String, !v.isEmpty, !v.hasPrefix("$(") else { return nil }
            return v
        }
        let options = StoreOptions(appGroup: setting("MiraAppGroup"), cloudKitContainer: setting("MiraCloudKitContainer"))
        if let container = try? MiraStoreFactory.makeContainer(options) { return container }
        var local = options
        local.cloudKitContainer = nil
        do {
            return try MiraStoreFactory.makeContainer(local)
        } catch {
            fatalError("Mira couldn't open its store: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(connections)
                .modelContainer(container)
                .onChange(of: session.revision) { replan() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { replan() }
            if phase == .background { scheduleRefresh() }
        }
        .backgroundTask(.appRefresh(Self.refreshTask)) {
            await connections.nudges?.replan()
            await scheduleRefresh()
        }
    }

    /// Plans nudges again after a change. Cheap: the planner is pure and the scheduler
    /// only swaps what differs.
    private func replan() {
        Task { await connections.nudges?.replan() }
    }

    private func scheduleRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTask)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
