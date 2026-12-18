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

    @MainActor
    static let container: ModelContainer = {
        if let c = try? MiraStoreFactory.makeContainer(options) { return c }
        var local = options
        local.cloudKitContainer = nil
        if let c = try? MiraStoreFactory.makeContainer(local) { return c }
        fatalError("Mira couldn't open its store")
    }()

    @MainActor
    static var commands: Commands { Commands(context: container.mainContext) }
}
