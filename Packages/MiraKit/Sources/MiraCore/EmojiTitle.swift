import Foundation

extension String {
    /// The title as it is drawn: "🌤morning routine" gets a space after a leading emoji, so the
    /// picture doesn't touch the words. What is stored stays as she, or her calendar, wrote it.
    /// A title from Nebula that starts with ✅ loses that mark: it looked done beside an empty box.
    public var emojiSpaced: String { withoutDoneMark.spacedAfterEmoji }

    private var spacedAfterEmoji: String {
        let start = drop { $0.isWhitespace }
        let rest = start.drop { $0.isPicture }
        guard rest.startIndex != start.startIndex, let next = rest.first, !next.isWhitespace,
              next.isLetter || next.isNumber else { return self }
        return start[..<rest.startIndex] + " " + rest
    }

    /// The title without a leading ✅ or ☑, which reads as "done already" beside an empty box. A
    /// title that is only the mark keeps it.
    public var withoutDoneMark: String {
        let start = drop { $0.isWhitespace }
        let rest = start.drop { $0.isDoneMark || $0.isWhitespace }
        guard let first = start.first, first.isDoneMark, !rest.isEmpty else { return self }
        return String(rest)
    }

    /// The emoji a name starts with ("🌿" of "🌿 peace"), for the one place that shows it.
    public var leadingEmoji: String? {
        let picture = drop { $0.isWhitespace }.prefix { $0.isPicture }
        return picture.isEmpty ? nil : String(picture)
    }

    /// The name without its leading emoji when `title` starts with the same one, so a task and
    /// its project don't show one picture twice ("♟ play chess" under "♟ learn chess"; UI 41).
    public func withoutEmoji(sharedWith title: String) -> String {
        guard let mine = leadingEmoji, mine == title.withoutDoneMark.leadingEmoji else { return self }
        return withoutLeadingEmoji
    }

    /// The name without the emoji it starts with, for beside its avatar and inside sentences
    /// ("Delete peace"). A name that is only emoji stays whole.
    public var withoutLeadingEmoji: String {
        let rest = drop { $0.isWhitespace || $0.isPicture }
        guard leadingEmoji != nil, !rest.isEmpty else { return self }
        return String(rest)
    }
}

extension Character {
    /// ✅ or ☑, with or without the mark that makes it a picture.
    fileprivate var isDoneMark: Bool { ["\u{2705}", "\u{2611}"].contains(unicodeScalars.first.map { String($0) }) }

    /// Drawn as a picture: an emoji, but not a plain digit, # or *, which are emoji only in part.
    fileprivate var isPicture: Bool {
        guard let first = unicodeScalars.first, first.properties.isEmoji else { return false }
        return first.properties.isEmojiPresentation || unicodeScalars.contains { $0.value == 0xFE0F } || first.value >= 0x1F000
    }
}
