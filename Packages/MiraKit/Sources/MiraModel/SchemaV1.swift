import Foundation
import SwiftData

/// Version 1's library models, frozen as they shipped, so the store knows what it is migrating
/// from. Never edit these; change the live models and add a schema version instead.
extension MiraSchemaV1 {
    @Model
    public final class Tracker {
        public var id: UUID = UUID()
        public var kindRaw: String = "custom"
        public var name: String = ""
        public var unit: String?
        public var goal: Double?
        public var styleRaw: String = "count"
        public var placementRaw: String = "today"
        public var readsHealth: Bool = false
        public var targetDayISO: String?
        public var itemID: UUID?
        public var sortOrder: Double = 0
        public var deletedAt: Date?

        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV1.TrackerLog.tracker)
        public var logs: [MiraSchemaV1.TrackerLog]? = []

        public init() {}
    }

    @Model
    public final class TrackerLog {
        public var id: UUID = UUID()
        public var dayISO: String = ""
        public var value: Double = 0
        public var label: String?
        public var createdAt: Date = Date()
        public var deletedAt: Date?
        public var tracker: MiraSchemaV1.Tracker?

        public init() {}
    }

    @Model
    public final class LibraryCollection {
        public var id: UUID = UUID()
        public var title: String = ""
        public var styleRaw: String = "shelf"
        public var statuses: [String] = ["want to", "in progress", "finished"]
        public var sortOrder: Double = 0
        public var deletedAt: Date?

        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV1.CollectionItem.collection)
        public var items: [MiraSchemaV1.CollectionItem]? = []

        public init() {}
    }

    @Model
    public final class CollectionItem {
        public var id: UUID = UUID()
        public var title: String = ""
        public var creator: String?
        public var status: String = ""
        public var rating: Int?
        public var tags: [String] = []
        public var note: String = ""
        public var startedAt: Date?
        public var finishedAt: Date?
        public var coverRef: String?
        public var createdAt: Date = Date()
        public var deletedAt: Date?

        public var collection: MiraSchemaV1.LibraryCollection?

        public init() {}
    }
}
