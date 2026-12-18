import Foundation
import SwiftData

/// Version 2's library models, frozen as they shipped, so a version 2 store knows what it is
/// migrating from. Never edit these; change the live models and add a schema version instead.
extension MiraSchemaV2 {
    @Model
    public final class LibraryCollection {
        public var id: UUID = UUID()
        public var title: String = ""
        public var styleRaw: String = "shelf"
        public var statuses: [String] = ["want to", "in progress", "finished"]
        public var sortOrder: Double = 0
        public var deletedAt: Date?
        public var sourceRaw: String?
        public var itemTypeRaw: String?

        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV2.CollectionItem.collection)
        public var items: [MiraSchemaV2.CollectionItem]? = []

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
        public var sourceID: String?
        public var itemTypeRaw: String?
        public var total: Double?
        public var runtime: Int?
        public var year: Int?
        public var link: String?
        @Attribute(.externalStorage) public var photo: Data?

        public var collection: MiraSchemaV2.LibraryCollection?

        public init() {}
    }
}
