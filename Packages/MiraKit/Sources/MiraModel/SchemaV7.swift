import Foundation
import SwiftData

/// Version 7's master list, frozen as it shipped (build 10 to build 12), so a version 7 store
/// knows what it is migrating from. It points at nothing and nothing points at it, so it is the
/// only model frozen here; the rest of version 7 is the live models, unchanged in version 8.
/// Never edit this; change the live model and add a version instead.
extension MiraSchemaV7 {
    @Model
    public final class MasterList {
        public var id: UUID = UUID()
        public var title: String = ""
        public var lines: [String] = []
        public var sortOrder: Double = 0
        public var deletedAt: Date?
        public var nebulaID: String?

        public init() {}
    }
}
