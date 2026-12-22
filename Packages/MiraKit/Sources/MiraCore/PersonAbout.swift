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

extension PersonAbout {
    /// How many days "Check in every 10 days" means: a day, a week, a month. Nil when it doesn't say.
    public var checkInDays: Int? {
        guard let c = checkIn?.lowercased(), let r = c.range(of: "every") else { return nil }
        let words = c[r.upperBound...].split(separator: " ").map(String.init)
        let n = words.first.flatMap(Int.init) ?? 1
        guard let unit = words.first(where: { Int($0) == nil }) else { return nil }
        switch unit {
        case "day", "days": return n
        case "week", "weeks": return n * 7
        case "fortnight": return 14
        case "month", "months": return n * 30
        default: return nil
        }
    }
}

/// A task about keeping in touch: "Check in with zoya", "🤝 catch up with Kofi".
public enum CheckInTitle {
    static let openers = ["check in with", "check in on", "check-in with", "catch up with", "follow up with", "reach out to", "call", "text"]

    public static func isCheckIn(_ title: String) -> Bool {
        let t = title.withoutDoneMark.withoutLeadingEmoji.lowercased().trimmingCharacters(in: .whitespaces)
        return openers.contains { t.hasPrefix($0 + " ") }
    }

    /// The one person a check-in names, from these names. Nil when it isn't a check-in or names
    /// nobody, or more than one.
    public static func person(in title: String, among names: [String]) -> String? {
        guard isCheckIn(title) else { return nil }
        let found = NameMatch.mentioned(in: title, among: names)
        return found.count == 1 ? found[0] : nil
    }
}

/// People folded by who they are to her ("friend", "family"), when there are enough to need it.
public enum PeopleGroups {
    /// Nil for a dozen or fewer, or when no one has a role. Every role is its own group, even with
    /// one person in it, so deleting someone never moves another person into "Others" (recheck
    /// N21); people with no role are "Others", last. Each group keeps the order it was given.
    public static func byRole<P: AnyObject>(_ people: [P], role: (P) -> String?, over limit: Int = 12) -> [(role: String, people: [P])]? {
        guard people.count > limit else { return nil }
        var order: [String] = []
        var groups: [String: [P]] = [:]
        for p in people {
            let r = role(p).map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? ""
            if groups[r] == nil { order.append(r) }
            groups[r, default: []].append(p)
        }
        var out: [(role: String, people: [P])] = []
        var others: [P] = []
        for r in order {
            let ps = groups[r] ?? []
            if r.isEmpty { others += ps } else { out.append((r, ps)) }
        }
        guard !out.isEmpty else { return nil }
        out.sort { $0.people.count > $1.people.count }
        if !others.isEmpty { out.append(("Others", people.filter { p in others.contains { $0 === p } })) }
        return out
    }
}
