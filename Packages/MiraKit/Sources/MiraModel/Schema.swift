import Foundation
import SwiftData

/// Version 1 of Mira's schema. Every later change adds a new `VersionedSchema`
/// and a stage in `MiraMigrationPlan`, so data on people's devices always migrates.
public enum MiraSchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            Entry.self, Occurrence.self,
            Area.self, Project.self, Milestone.self,
            Habit.self, HabitLog.self, Routine.self,
            Tracker.self, TrackerLog.self,
            Person.self, LibraryCollection.self, CollectionItem.self,
            MasterList.self, DayRecord.self, CalendarLink.self,
            Page.self, CaptureLine.self,
        ]
    }
}

public enum MiraMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [MiraSchemaV1.self] }
    public static var stages: [MigrationStage] { [] }
}

/// Where the store lives and whether it syncs.
public struct StoreOptions: Sendable {
    /// Keep everything in memory. For previews and tests.
    public var inMemory: Bool
    /// The App Group shared with widgets and intents, such as "group.app.mira".
    public var appGroup: String?
    /// The iCloud container, such as "iCloud.app.mira". nil turns sync off.
    public var cloudKitContainer: String?

    public init(inMemory: Bool = false, appGroup: String? = nil, cloudKitContainer: String? = nil) {
        self.inMemory = inMemory
        self.appGroup = appGroup
        self.cloudKitContainer = cloudKitContainer
    }

    public static let preview = StoreOptions(inMemory: true)
}

public enum MiraStoreFactory {
    /// Makes the one store the app, widgets and intents share.
    public static func makeContainer(_ options: StoreOptions = StoreOptions()) throws -> ModelContainer {
        let schema = Schema(versionedSchema: MiraSchemaV1.self)
        let cloud: ModelConfiguration.CloudKitDatabase =
            options.cloudKitContainer.map { .private($0) } ?? .none

        let configuration: ModelConfiguration
        if options.inMemory {
            configuration = ModelConfiguration("Mira", schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else if let group = options.appGroup,
                  let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) {
            configuration = ModelConfiguration("Mira", schema: schema,
                                               url: folder.appending(path: "Mira.store"),
                                               cloudKitDatabase: cloud)
        } else {
            configuration = ModelConfiguration("Mira", schema: schema, cloudKitDatabase: cloud)
        }
        return try ModelContainer(for: schema, migrationPlan: MiraMigrationPlan.self, configurations: [configuration])
    }
}
