import Foundation

/// Note topics as Notes › By topic lists them (build 13, 3.14): every topic a note has, and the
/// ones she made with "Add a topic" that no note has yet. "" is "No topic", always last.
public enum NoteTopics {
    /// The topic cards, in order: A to Z, "No topic" last.
    public static func keys(noteTopics: [String?], made: [String]) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for t in noteTopics.map({ $0 ?? "" }) + made where !seen.contains(t.lowercased()) {
            seen.insert(t.lowercased()); out.append(t)
        }
        return out.sorted { a, b in a.isEmpty ? false : b.isEmpty ? true : a.localizedStandardCompare(b) == .orderedAscending }
    }

    /// "Add a topic": the made list with `name` added, or nil when it's empty or already a topic
    /// (the same word in any case).
    public static func adding(_ name: String, to made: [String], existing: [String]) -> [String]? {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !(existing + made).contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) else { return nil }
        return made + [t]
    }

    /// The made topics still empty: once a note has one, it is a topic like any other.
    public static func stillEmpty(_ made: [String], noteTopics: [String?]) -> [String] {
        let used = Set(noteTopics.compactMap { $0?.lowercased() })
        return made.filter { !used.contains($0.lowercased()) }
    }
}
