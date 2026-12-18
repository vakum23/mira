import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDesign
import MiraFeatures
import MiraPreviewData

@main
struct MiraApp: App {
    private let container: ModelContainer
    @State private var session: MiraSession

    init() {
        MiraFonts.register()
        #if DEBUG
        // Run with -MiraPreviewWorld YES (in the scheme, off by default) to open on the
        // prototype's world, pinned to Thu Dec 17 at 2:20 PM, in memory only.
        if UserDefaults.standard.bool(forKey: "MiraPreviewWorld") {
            let container = PreviewWorld.makeContainer()
            self.container = container
            self._session = State(initialValue: MiraSession(context: container.mainContext,
                                                            today: { PreviewWorld.today },
                                                            minuteNow: { 14 * 60 + 20 }))
            return
        }
        #endif
        let container = Self.makeStore()
        self.container = container
        self._session = State(initialValue: MiraSession(context: container.mainContext))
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
                .modelContainer(container)
        }
    }
}
