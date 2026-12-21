import Foundation

/// What she wrote about a person, split for showing: who they are, anything else, and how often
/// to check in. Nebula's import runs them together ("friend", "closest friend", "Check in every 10
/// days."), so the page read "friend closest friend Check in every 10 days.". What is stored
/// stays as it is.
public struct PersonAbout: Equatable, Sendable {
    /// "closest friend". Nil when nothing says.
    public var role: String?
    /// The rest of what she wrote.
    public var notes: String?
    /// "Check in every 10 days".
    public var checkIn: String?

    public init(_ about: String) {
        var text = about
        if let r = text.range(of: #"check in every[^.\n·]*\.?"#, options: [.regularExpression, .caseInsensitive]) {
            checkIn = Self.trim(String(text[r])).capitalizedFirst
            text.replaceSubrange(r, with: "\n")
        }
        var parts: [String] = []
        for piece in text.components(separatedBy: .newlines).flatMap({ $0.components(separatedBy: " · ") }) {
            // A sentence keeps its full stop; a role doesn't have one.
            let t = piece.trimmingCharacters(in: .whitespaces)
            let words = Self.trim(t)
            guard !words.isEmpty, !parts.contains(where: { Self.trim($0).lowercased() == words.lowercased() }) else { continue }
            parts.append(t.contains(". ") ? t : words)
        }
        // "friend" then "closest friend" is one role said twice: keep the fuller one.
        if parts.count > 1 {
            let (a, b) = (parts[0], parts[1])
            if Self.says(b, a) { parts.removeFirst() } else if Self.says(a, b) { parts.remove(at: 1) }
        }
        role = parts.first
        notes = parts.count > 1 ? parts.dropFirst().joined(separator: "\n") : nil
    }

    /// True when a short phrase holds the other as whole words.
    private static func says(_ phrase: String, _ word: String) -> Bool {
        phrase.split(separator: " ").count <= 4 && " \(phrase.lowercased()) ".contains(" \(word.lowercased()) ")
    }

    private static func trim(_ s: String) -> String {
        s.trimmingCharacters(in: CharacterSet(charactersIn: " .,;·").union(.whitespacesAndNewlines))
    }
}
