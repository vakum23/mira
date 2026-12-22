import Foundation
import MiraCore
import MiraModel

// Filing an Inbox line into a collection or a tracker (UX review W8): "Listening: Blue Train"
// goes into Albums, "ran 5k" is logged on Running. The line leaves the Inbox; one Undo puts it
// back and takes the thing or the log away.

extension Commands {
    /// The line as a thing for a collection: a short "Listening:" or "Read -" in front goes.
    static func thingTitle(from line: String) -> String {
        let t = line.trimmingCharacters(in: .whitespacesAndNewlines)
        for mark in [":", " - ", " – "] {
            if let r = t.range(of: mark) {
                let head = t[..<r.lowerBound], rest = t[r.upperBound...].trimmingCharacters(in: .whitespaces)
                if !rest.isEmpty, head.split(separator: " ").count <= 2 { return rest }
            }
        }
        return t
    }

    /// The first number in the line ("ran 5.5k", "read 30 pages"), else 1, a count of one.
    static func trackerValue(from line: String) -> Double {
        guard let r = line.range(of: #"\d+(?:[.,]\d+)?"#, options: .regularExpression) else { return 1 }
        return Double(line[r].replacingOccurrences(of: ",", with: ".")) ?? 1
    }

    /// Files an Inbox line into a collection as a new thing. Undo brings the line back and takes
    /// the thing away.
    public func fileIntoCollection(_ entry: Entry, _ collection: LibraryCollection) throws -> Undo {
        let title = Self.thingTitle(from: entry.title)
        let (_, added) = try addItem(title, to: collection)
        entry.deletedAt = Date()
        let mark = record(.sorted, what: entry.title, why: collection.title, target: entry.id)
        try? context.save()
        return Undo("Added to \(collection.title)") { [self] in
            entry.deletedAt = nil
            mark.undoneAt = Date()
            try added.revert()
            try? self.context.save()
        }
    }

    /// Makes a collection named `title` and files the line into it. One Undo takes both back.
    public func fileIntoNewCollection(_ entry: Entry, title: String) throws -> Undo {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw DomainError.emptyTitle }
        let (collection, made) = try addCollection(title: name, style: .shelf)
        let filed = try fileIntoCollection(entry, collection)
        return Undo.combined("Added to \(collection.title), a new collection", [made, filed])
    }

    /// Logs an Inbox line on a tracker, on the line's day (or today): its number, or one. Undo
    /// brings the line back and takes the log away.
    public func logToTracker(_ entry: Entry, _ tracker: Tracker) -> Undo {
        let day = entry.day ?? today()
        let logged = log(tracker, on: day, value: Self.trackerValue(from: entry.title), label: entry.title)
        entry.deletedAt = Date()
        let mark = record(.sorted, what: entry.title, why: tracker.name, target: entry.id)
        try? context.save()
        return Undo("Logged on \(tracker.name)") { [self] in
            entry.deletedAt = nil
            mark.undoneAt = Date()
            try logged.revert()
            try? self.context.save()
        }
    }
}
