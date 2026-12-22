import Foundation
import SwiftData

/// Something Mira learned from a correction: lines with these words file this way.
///
/// Made when she changes what a parsed line became (a task to a note, into a project, under a
/// topic). Next time a line with the same words is read, Mira files it the way she corrected it,
/// and says so in "Mira did". Every field has a default (CloudKit).
@Model
public final class FilingRule {
    public var id: UUID = UUID()
    /// The line's content words, lowercased and sorted, joined by spaces ("call vet").
    public var words: String = ""
    /// The line as she wrote it the time Mira learned, for "like “call the vet” last time".
    public var example: String = ""
    /// What it became: a task, an event or a note. nil leaves the reading alone.
    public var kindRaw: String?
    public var projectID: UUID?
    public var topic: String?
    /// How many times it has filed a line.
    public var uses: Int = 0
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var deletedAt: Date?

    public init(words: String, example: String) {
        self.words = words
        self.example = example
    }

    public var wordSet: Set<String> { Set(words.split(separator: " ").map(String.init)) }
}

/// One thing Mira did on her own, for the "Mira did" list in Inbox: what changed, why, and
/// enough to take it back later, even after the app has closed.
@Model
public final class MiraAction {
    public enum Kind: String, Codable, Sendable {
        /// Made a task, event or note from a line.
        case filed
        /// Made a new habit from a line ("stretch every morning").
        case habit
        /// Logged a habit or a mood from a line.
        case logged
        /// Tagged a collection thing finished or started from a line.
        case tagged
        /// Added a thing to a collection from the lines under its heading.
        case added
        /// Moved a thing to the collection that matches it (a film out of Shows). Its
        /// `tagsBefore` holds the id of the collection it was in.
        case moved
        /// A task carried forward to a later day (Close out, "Tomorrow", Move). Not shown in
        /// "Mira did": it's where the "from yesterday" chip comes from. `tagsBefore` holds
        /// [from day, to day] as ISO dates. Kept here so the mark needs no schema change.
        case carried
        /// She filed an Inbox line herself. Not shown in "Mira did": it's what "Filed today"
        /// counts. `what` is the line, `why` where it went. Kept here, like `carried`, so the
        /// count needs no schema change.
        case sorted
    }

    public var id: UUID = UUID()
    public var at: Date = Date()
    public var kindRaw: String = Kind.filed.rawValue
    /// What she sees: "Filed “call the vet” as a task for today".
    public var what: String = ""
    /// Why Mira did it: "You wrote a day", "Like “call the vet” last time".
    public var why: String = ""
    /// What to take back: an entry, a habit, a log or a collection thing.
    public var targetID: UUID?
    /// A tagged thing's tags and days before, to put back.
    public var tagsBefore: [String]?
    public var startedBefore: Date?
    public var finishedBefore: Date?
    /// Set when she took it back.
    public var undoneAt: Date?

    public init(_ kind: Kind, what: String, why: String, targetID: UUID?) {
        self.kindRaw = kind.rawValue
        self.what = what
        self.why = why
        self.targetID = targetID
    }

    public var kind: Kind { Kind(rawValue: kindRaw) ?? .filed }
}
