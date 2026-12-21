import Foundation
import SwiftData
import MiraCore
import MiraModel

// What every import into Mira shares (Nebula's and the Mira file's): one step at a time, one save,
// one Undo.

/// One step of an import; the screen runs them a few at a time to show "x of N filed".
public struct ImportStep {
    public let run: () -> Void
    public init(_ run: @escaping () -> Void) { self.run = run }
}

/// A collection thing that came in with no cover, for `Commands.fetchCovers`.
public struct CoverJob: Sendable, Equatable {
    public let itemID: UUID
    public let title: String
    public let creator: String?
    public let source: CollectionSource
    public let type: ItemType
}

/// Everything an import made or touched, saved once and taken back in one Undo. Nothing is saved
/// until `save`, and autosave waits until then too.
@MainActor
final class ImportLedger {
    private let commands: Commands
    private var context: ModelContext { commands.context }
    private(set) var created: [any PersistentModel] = []
    private var reverts: [() -> Void] = []
    private var wasAutosaving: Bool?

    init(_ commands: Commands) { self.commands = commands }

    func begin() {
        if wasAutosaving == nil { wasAutosaving = context.autosaveEnabled }
        context.autosaveEnabled = false
    }

    func made(_ model: any PersistentModel) { created.append(model) }
    /// A change to something she already had, and how to take it back.
    func revert(_ back: @escaping () -> Void) { reverts.append(back) }

    /// Throws when the save fails, with everything put back, so the screen never says "All in."
    /// for nothing saved.
    func save(_ message: String) throws -> Undo {
        defer { if let was = wasAutosaving { context.autosaveEnabled = was; wasAutosaving = nil } }
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        let made = created, undoSteps = reverts, commands = self.commands
        return Undo(message) {
            for r in undoSteps.reversed() { r() }
            for m in made.reversed() { commands.context.delete(m) }
            try commands.context.save()
        }
    }
}

extension Commands {
    /// Looks up covers for the collection things that came in without one, as adding a thing by
    /// hand does. `lookup` asks the thing's catalogue and returns a cover ref, or nil.
    @discardableResult
    public func fetchCovers(_ jobs: [CoverJob], _ lookup: (CoverJob) async -> String?) async -> Int {
        var found = 0
        for job in jobs {
            guard let ref = await lookup(job), !ref.isEmpty else { continue }
            let id = job.itemID
            guard let item = try? context.fetch(FetchDescriptor<CollectionItem>(predicate: #Predicate { $0.id == id })).first,
                  item.coverRef == nil else { continue }
            _ = setCover(item, ref)
            found += 1
        }
        return found
    }
}
