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
        // Until phase 2, debug builds open on the prototype's world, pinned to Thu Dec 17,
        // in memory only. Nothing is saved between launches.
        let container = PreviewWorld.makeContainer()
        let session = MiraSession(context: container.mainContext, today: { PreviewWorld.today })
        #else
        let container = try! MiraStoreFactory.makeContainer(StoreOptions())
        let session = MiraSession(context: container.mainContext)
        #endif
        self.container = container
        self._session = State(initialValue: session)
    }

    var body: some Scene {
        WindowGroup {
            FoundationGallery()
                .environment(session)
                .modelContainer(container)
        }
    }
}
