#if DEBUG
import Foundation
import SwiftData
import CoreData

/// Debug builds only: pushes Mira's record types to the CloudKit Development environment, so
/// they can be deployed to Production in the CloudKit Console (or with `xcrun cktool`).
/// Run once with -MiraInitCloudKitSchema YES on a simulator or Mac signed in to iCloud.
/// It uses a throwaway local store, so nothing on the device changes.
public enum CloudKitSchema {
    public static func initialize(containerID: String) throws {
        guard let model = NSManagedObjectModel.makeManagedObjectModel(for: MiraSchemaCurrent.models) else {
            throw CocoaError(.featureUnsupported)
        }
        let url = FileManager.default.temporaryDirectory.appending(path: "MiraSchema-\(UUID().uuidString).store")
        let description = NSPersistentStoreDescription(url: url)
        description.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: containerID)
        description.shouldAddStoreAsynchronously = false
        let container = NSPersistentCloudKitContainer(name: "Mira", managedObjectModel: model)
        container.persistentStoreDescriptions = [description]
        var loadError: Error?
        container.loadPersistentStores { _, error in loadError = error }
        if let loadError { throw loadError }
        try container.initializeCloudKitSchema(options: [])
        for store in container.persistentStoreCoordinator.persistentStores {
            try? container.persistentStoreCoordinator.remove(store)
        }
        try? FileManager.default.removeItem(at: url)
    }
}
#endif
