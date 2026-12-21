import Foundation

/// The words on the one button that finishes a thing in Library (question 12, Dec 21).
public enum FinishWords {
    /// "Read it", "Watched it", "Been there": named after the collection's finish tag, or after
    /// the thing itself when the tag is a general one ("Completed"). Her own words are kept.
    public static func button(tag: String, type: ItemType) -> String {
        switch tag.trimmingCharacters(in: .whitespaces).lowercased() {
        case "read", "read it": "Read it"
        case "watched", "watched it": "Watched it"
        case "played", "played it": "Played it"
        case "seen", "seen it": "Seen it"
        case "loved", "loved it": "Loved it"
        case "made", "made it": "Made it"
        case "been", "been there": "Been there"
        case "completed", "complete", "finished", "done": general(type)
        default: "Mark as “\(tag)”"
        }
    }

    private static func general(_ type: ItemType) -> String {
        switch type {
        case .book, .manga: "Read it"
        case .show, .anime, .film: "Watched it"
        case .game: "Played it"
        case .audiobook, .podcast, .music: "Heard it"
        case .recipe: "Made it"
        case .art: "Seen it"
        case .other: "Finished it"
        }
    }
}
