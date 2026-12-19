import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraDomain

/// The one store, opened the same way by the app, its widgets and its intents.
/// The App Group lets widgets read it; without one (sync off) widgets show nothing.
enum SharedStore {
    static func setting(_ key: String) -> String? {
        guard let v = Bundle.main.object(forInfoDictionaryKey: key) as? String, !v.isEmpty, !v.hasPrefix("$(") else { return nil }
        return v
    }

    static var options: StoreOptions {
        StoreOptions(appGroup: setting("MiraAppGroup"), cloudKitContainer: setting("MiraCloudKitContainer"))
    }

    /// How the store opened. Only the app itself keeps an unreadable store aside and starts
    /// fresh; a widget or intent never moves the file out from under the app, and opens in
    /// memory instead. Never a crash (audit item 2, Dec 18).
    @MainActor
    static let opening: StoreOpening = {
        let isExtension = Bundle.main.bundlePath.hasSuffix(".appex")
        if !isExtension { return MiraStoreFactory.openOrRecover(options) }
        if let c = try? MiraStoreFactory.makeContainer(options) { return StoreOpening(container: c, problem: nil) }
        var local = options
        local.cloudKitContainer = nil
        if let c = try? MiraStoreFactory.makeContainer(local) { return StoreOpening(container: c, problem: .syncOff) }
        return MiraStoreFactory.openOrRecover(StoreOptions.preview)
    }()

    @MainActor
    static var container: ModelContainer { opening.container }

    @MainActor
    static var commands: Commands { Commands(context: container.mainContext) }
}
