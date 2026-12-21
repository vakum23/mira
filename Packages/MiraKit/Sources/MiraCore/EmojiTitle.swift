import Foundation

extension String {
    /// The title as it is drawn: "🌤morning routine" gets a space after a leading emoji, so the
    /// picture doesn't touch the words. What is stored stays as she, or her calendar, wrote it.
    public var emojiSpaced: String {
        let start = drop { $0.isWhitespace }
        let rest = start.drop { $0.isPicture }
        guard rest.startIndex != start.startIndex, let next = rest.first, !next.isWhitespace,
              next.isLetter || next.isNumber else { return self }
        return start[..<rest.startIndex] + " " + rest
    }
}

extension Character {
    /// Drawn as a picture: an emoji, but not a plain digit, # or *, which are emoji only in part.
    fileprivate var isPicture: Bool {
        guard let first = unicodeScalars.first, first.properties.isEmoji else { return false }
        return first.properties.isEmojiPresentation || unicodeScalars.contains { $0.value == 0xFE0F } || first.value >= 0x1F000
    }
}
