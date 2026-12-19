import Foundation
import SwiftData
import MiraCore

/// After the V4 to V5 stage: done projects from before were shown as finished on their last
/// edit, so that's the day they keep.
enum ProjectUpgrade {
    // Runs inside the version 5 stage, so it reads version 5's frozen projects.
    static func fill(_ context: ModelContext) {
        let done = ProjectStatus.done.rawValue
        let projects = (try? context.fetch(FetchDescriptor<MiraSchemaV5.Project>(predicate: #Predicate { $0.statusRaw == done }))) ?? []
        for p in projects where p.finishedAt == nil { p.finishedAt = p.updatedAt }
    }
}
