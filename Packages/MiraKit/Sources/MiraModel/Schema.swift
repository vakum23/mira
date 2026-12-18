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
            MiraSchemaV1.Tracker.self, MiraSchemaV1.TrackerLog.self,
            Person.self, MiraSchemaV1.LibraryCollection.self, MiraSchemaV1.CollectionItem.self,
            MasterList.self, DayRecord.self, CalendarLink.self,
            Page.self, CaptureLine.self,
        ]
    }
}

/// Version 2: trackers of any kind (a daily check, a number, a thing) with their settings in one
/// blob, and collections that know their catalogue and keep their own photos. Every new field
/// is optional, so the stage is light; after it, each old tracker and collection is given the
/// settings it always implied (mood is a daily check with faces, reading follows a book).
public enum MiraSchemaV2: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            Entry.self, Occurrence.self,
            Area.self, Project.self, Milestone.self,
            Habit.self, HabitLog.self, Routine.self,
            Tracker.self, TrackerLog.self,
            Person.self, MiraSchemaV2.LibraryCollection.self, MiraSchemaV2.CollectionItem.self,
            MasterList.self, DayRecord.self, CalendarLink.self,
            Page.self, CaptureLine.self,
        ]
    }
}

/// Version 3 (Dec 18): collection things are tagged with her own words instead of moving
/// through statuses. A collection keeps its tags and, optionally, the two Mira adds on its own
/// (start and finish). Each old status becomes a tag in plain words.
public enum MiraSchemaV3: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }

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

/// Version 4 (Dec 18): filing that learns. What Mira learned from her corrections, and the
/// "Mira did" list of what Mira filed on her own. Two new models, nothing else changes, so the
/// stage is light.
public enum MiraSchemaV4: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(4, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        MiraSchemaV3.models + [FilingRule.self, MiraAction.self]
    }
}

/// The schema the app runs on now.
public typealias MiraSchemaCurrent = MiraSchemaV4

public enum MiraMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [MiraSchemaV1.self, MiraSchemaV2.self, MiraSchemaV3.self, MiraSchemaV4.self]
    }
    public static var stages: [MigrationStage] { [v1toV2, v2toV3, v3toV4] }

    static let v3toV4 = MigrationStage.lightweight(fromVersion: MiraSchemaV3.self, toVersion: MiraSchemaV4.self)

    static let v2toV3 = MigrationStage.custom(
        fromVersion: MiraSchemaV2.self, toVersion: MiraSchemaV3.self,
        willMigrate: nil,
        didMigrate: { context in
            TagUpgrade.fill(context)
            try context.save()
        })

    static let v1toV2 = MigrationStage.custom(
        fromVersion: MiraSchemaV1.self, toVersion: MiraSchemaV2.self,
        willMigrate: nil,
        didMigrate: { context in
            LibraryUpgrade.fill(context)
            try context.save()
        })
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
        let schema = Schema(versionedSchema: MiraSchemaCurrent.self)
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
