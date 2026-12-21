import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

/// What Mira thinks a line she could hardly read says, for the "Couldn't read this" card.
public struct UnreadGuess: Equatable, Sendable {
    /// The words as she read them. "Yes, that" files these.
    public var words: String
    /// The guess chip: "task · spanish flashcards?".
    public var label: String
}

extension Queries {
    /// Mira's guess at a line waiting as "couldn't read this", or nil when what she read has no
    /// word in it (then the card offers only "Type it").
    public func unreadGuess(for entry: Entry) -> UnreadGuess? {
        guard entry.suggestion == "illegible" else { return nil }
        let words = entry.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard words.range(of: #"\p{L}{3,}"#, options: .regularExpression) != nil else { return nil }
        let kind: String
        switch RuleParser.parse(words, context: parseContext(day: entry.sourceLine?.page?.day ?? entry.day ?? LocalDay(entry.createdAt))).kind {
        case .event: kind = "event"
        case .note: kind = "note"
        default: kind = "task"
        }
        return UnreadGuess(words: words, label: "\(kind) · \(words)\(words.hasSuffix("?") ? "" : "?")")
    }
}

extension Commands {
    /// "Yes, that": the line says what Mira guessed, so it is read and filed as if typed out.
    public func acceptUnread(_ entry: Entry) throws -> Undo {
        guard let guess = Queries(context).unreadGuess(for: entry) else { throw DomainError.notFound }
        return try retype(entry, as: guess.words)
    }
}
