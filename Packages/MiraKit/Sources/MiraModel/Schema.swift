import Foundation
import SwiftData

/// Version 1 of Mira's schema. Every later change adds a new `VersionedSchema`
/// and a stage in `MiraMigrationPlan`, so data on people's devices always migrates.
public enum MiraSchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            MiraSchemaV4.Entry.self, MiraSchemaV4.Occurrence.self,
            MiraSchemaV4.Area.self, MiraSchemaV4.Project.self, MiraSchemaV4.Milestone.self,
            MiraSchemaV5.Habit.self, MiraSchemaV5.HabitLog.self, MiraSchemaV5.Routine.self,
            MiraSchemaV1.Tracker.self, MiraSchemaV1.TrackerLog.self,
            MiraSchemaV4.Person.self, MiraSchemaV1.LibraryCollection.self, MiraSchemaV1.CollectionItem.self,
            MiraSchemaV5.MasterList.self, MiraSchemaV5.DayRecord.self, MiraSchemaV5.CalendarLink.self,
            MiraSchemaV4.Page.self, MiraSchemaV4.CaptureLine.self,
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
            MiraSchemaV4.Entry.self, MiraSchemaV4.Occurrence.self,
            MiraSchemaV4.Area.self, MiraSchemaV4.Project.self, MiraSchemaV4.Milestone.self,
            MiraSchemaV5.Habit.self, MiraSchemaV5.HabitLog.self, MiraSchemaV5.Routine.self,
            MiraSchemaV5.Tracker.self, MiraSchemaV5.TrackerLog.self,
            MiraSchemaV4.Person.self, MiraSchemaV2.LibraryCollection.self, MiraSchemaV2.CollectionItem.self,
            MiraSchemaV5.MasterList.self, MiraSchemaV5.DayRecord.self, MiraSchemaV5.CalendarLink.self,
            MiraSchemaV4.Page.self, MiraSchemaV4.CaptureLine.self,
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
            MiraSchemaV4.Entry.self, MiraSchemaV4.Occurrence.self,
            MiraSchemaV4.Area.self, MiraSchemaV4.Project.self, MiraSchemaV4.Milestone.self,
            MiraSchemaV5.Habit.self, MiraSchemaV5.HabitLog.self, MiraSchemaV5.Routine.self,
            MiraSchemaV5.Tracker.self, MiraSchemaV5.TrackerLog.self,
            MiraSchemaV4.Person.self, MiraSchemaV5.LibraryCollection.self, MiraSchemaV5.CollectionItem.self,
            MiraSchemaV5.MasterList.self, MiraSchemaV5.DayRecord.self, MiraSchemaV5.CalendarLink.self,
            MiraSchemaV4.Page.self, MiraSchemaV4.CaptureLine.self,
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

/// Version 5 (Dec 19): a project keeps the day it was finished, instead of showing its last
/// edit as "finished". Done projects from before are given their last edit, which is what
/// they showed until now.
public enum MiraSchemaV5: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(5, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            MiraSchemaV5.Entry.self, MiraSchemaV5.Occurrence.self,
            MiraSchemaV5.Area.self, MiraSchemaV5.Project.self, MiraSchemaV5.Milestone.self,
            MiraSchemaV5.Habit.self, MiraSchemaV5.HabitLog.self, MiraSchemaV5.Routine.self,
            MiraSchemaV5.Tracker.self, MiraSchemaV5.TrackerLog.self,
            MiraSchemaV5.Person.self, MiraSchemaV5.LibraryCollection.self, MiraSchemaV5.CollectionItem.self,
            MiraSchemaV5.MasterList.self, MiraSchemaV5.DayRecord.self, MiraSchemaV5.CalendarLink.self,
            MiraSchemaV5.Page.self, MiraSchemaV5.CaptureLine.self,
            FilingRule.self, MiraAction.self,
        ]
    }
}

/// Version 6 (Dec 19): each record Mira brought in from Nebula keeps its Nebula id, so importing
/// the same backup again, on any device, makes no doubles. Calendars keep which ones she switched
/// on (an allow-list, so a calendar Mira hasn't seen starts off) and their account, to match them
/// across devices. A day keeps the cards she hid for it. Every new field has a default or is
/// optional; after the stage each calendar link is given the choice it had (shown unless hidden).
public enum MiraSchemaV6: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(6, 0, 0) }

    public static var models: [any PersistentModel.Type] {
        [
            Entry.self, Occurrence.self,
            Area.self, Project.self, Milestone.self,
            Habit.self, HabitLog.self, Routine.self,
            Tracker.self, TrackerLog.self,
            Person.self, LibraryCollection.self, CollectionItem.self,
            MasterList.self, DayRecord.self, CalendarLink.self,
            Page.self, CaptureLine.self,
            FilingRule.self, MiraAction.self,
        ]
    }
}

/// The schema the app runs on now.
public typealias MiraSchemaCurrent = MiraSchemaV6

public enum MiraMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [MiraSchemaV1.self, MiraSchemaV2.self, MiraSchemaV3.self, MiraSchemaV4.self, MiraSchemaV5.self, MiraSchemaV6.self]
    }
    public static var stages: [MigrationStage] { [v1toV2, v2toV3, v3toV4, v4toV5, v5toV6] }

    static let v5toV6 = MigrationStage.custom(
        fromVersion: MiraSchemaV5.self, toVersion: MiraSchemaV6.self,
        willMigrate: nil,
        didMigrate: { context in
            CalendarUpgrade.fill(context)
            try context.save()
        })

    static let v4toV5 = MigrationStage.custom(
        fromVersion: MiraSchemaV4.self, toVersion: MiraSchemaV5.self,
        willMigrate: nil,
        didMigrate: { context in
            ProjectUpgrade.fill(context)
            try context.save()
        })

    static let v3toV4 = MigrationStage.lightweight(fromVersion: MiraSchemaV3.self, toVersion: MiraSchemaV4.self)

    static let v2toV3 = MigrationStage.custom(
        fromVersion: MiraSchemaV2.self, toVersion: MiraSchemaV3.self,
        willMigrate: nil,
        didMigrate: { context in
            TagUpgrade.fillFrozen(context)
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
    /// A folder to keep the store in instead of the App Group's or the default. For tests.
    public var folder: URL?

    public init(inMemory: Bool = false, appGroup: String? = nil, cloudKitContainer: String? = nil, folder: URL? = nil) {
        self.folder = folder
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
        } else if let folder = options.folder {
            configuration = ModelConfiguration("Mira", schema: schema, url: folder.appending(path: "Mira.store"), cloudKitDatabase: cloud)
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

    /// The store's file, where it has one.
    public static func storeURL(_ options: StoreOptions) -> URL? {
        if options.inMemory { return nil }
        if let folder = options.folder { return folder.appending(path: "Mira.store") }
        if let group = options.appGroup,
           let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) {
            return folder.appending(path: "Mira.store")
        }
        return ModelConfiguration("Mira").url
    }

    /// Opens the store, and never crashes the app when it can't: with sync, then without, then
    /// once more; then the file that won't open is kept as a dated copy beside it (nothing is
    /// deleted) and a fresh store opens; last, a store in memory. Says what happened, so Mira
    /// can tell her plainly.
    public static func openOrRecover(_ options: StoreOptions) -> StoreOpening {
        if let c = try? makeContainer(options) { return StoreOpening(container: c, problem: nil) }
        var local = options
        local.cloudKitContainer = nil
        let syncProblem: StoreProblem? = options.cloudKitContainer == nil ? nil : .syncOff
        if let c = try? makeContainer(local) { return StoreOpening(container: c, problem: syncProblem) }
        if let c = try? makeContainer(local) { return StoreOpening(container: c, problem: syncProblem) }
        if let url = storeURL(local), let kept = moveAside(url), let c = try? makeContainer(local) {
            return StoreOpening(container: c, problem: .keptAside(kept))
        }
        let memory = (try? makeContainer(.preview)) ?? { fatalError("Mira couldn't make a store in memory") }()
        return StoreOpening(container: memory, problem: .memoryOnly)
    }

    /// Renames the store and its journal files to "Mira-kept-<date>.store…". Returns the new store URL.
    static func moveAside(_ url: URL) -> URL? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return nil }
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let kept = url.deletingLastPathComponent().appending(path: "Mira-kept-\(stamp).store")
        for suffix in ["", "-shm", "-wal"] {
            let from = URL(fileURLWithPath: url.path + suffix)
            guard fm.fileExists(atPath: from.path) else { continue }
            do { try fm.moveItem(at: from, to: URL(fileURLWithPath: kept.path + suffix)) } catch { if suffix.isEmpty { return nil } }
        }
        return kept
    }
}

/// What went wrong opening the store, for Mira to say plainly.
public enum StoreProblem: Equatable, Sendable {
    /// iCloud wouldn't open; everything is on this device only for now.
    case syncOff
    /// The store couldn't be read; it's kept here as a copy and a fresh one opened.
    case keptAside(URL)
    /// Nothing could be opened on disk; this session is in memory and won't be kept.
    case memoryOnly
}

public struct StoreOpening {
    public let container: ModelContainer
    public let problem: StoreProblem?
    public init(container: ModelContainer, problem: StoreProblem?) {
        self.container = container
        self.problem = problem
    }
}

/// What the account card says about sync: the truth, from iCloud and how the data opened.
public enum SyncState: Equatable {
    case on, noICloud, thisDeviceOnly

    public static func now(_ problem: StoreProblem?, iCloud: Bool = FileManager.default.ubiquityIdentityToken != nil) -> SyncState {
        if problem != nil { return .thisDeviceOnly }
        return iCloud ? .on : .noICloud
    }

    public var isOn: Bool { self == .on }

    public var words: String {
        switch self {
        case .on: "Syncs with iCloud · Mac, iPad, iPhone, Watch"
        case .noICloud: "Not syncing: sign in to iCloud in Settings to sync"
        case .thisDeviceOnly: "Not syncing: on this device only"
        }
    }
}
