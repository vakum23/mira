import Foundation

/// How many things a collection holds, in words: "12 books", "1 book", and "42 items" for a name
/// that doesn't count well ("📚 books to read before thirty", "cinephile").
public enum CollectionCount {
    public static func label(_ n: Int, title: String) -> String {
        guard n > 0 else { return "No items yet" }
        let t = title.withoutLeadingEmoji.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let plural = t.hasSuffix("s") && !t.hasSuffix("ss") && !t.hasSuffix("ies") && !t.hasSuffix("series") && !t.contains(" ")
        guard plural else { return n == 1 ? "1 item" : "\(n) items" }
        return n == 1 ? "1 \(t.dropLast())" : "\(n) \(t)"
    }
}

/// Whether a book the catalogue found is the one she means. A wrong cover is worse than none.
public enum BookMatching {
    public static func same(_ mine: String, _ theirs: String) -> Bool {
        let a = words(mine), b = words(theirs)
        guard !a.isEmpty, !b.isEmpty else { return false }
        if a == b { return true }
        // A subtitle on one side only: "Beloved: a novel", "Cracking the Coding Interview, 6th edition".
        let (short, long) = a.count < b.count ? (a, b) : (b, a)
        if Array(long.prefix(short.count)) != short { return false }
        // One bare word isn't enough ("It", "Beloved") unless a subtitle mark follows it.
        return short.count > 2 || words(main(mine)) == words(main(theirs))
    }

    /// The same author by family name, or one side doesn't say.
    public static func sameAuthor(_ mine: String, _ theirs: String?) -> Bool {
        guard let last = words(mine).last, let theirs else { return true }
        let names = words(theirs)
        return names.isEmpty || names.contains(last) || names.last.map { words(mine).contains($0) } ?? false
    }

    /// The title before its subtitle.
    private static func main(_ s: String) -> String {
        s.split(whereSeparator: { ":(–—".contains($0) }).first.map(String.init) ?? s
    }

    private static func words(_ s: String) -> [String] {
        var w = s.withoutLeadingEmoji.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "’", with: "").replacingOccurrences(of: "'", with: "")
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
        if w.count > 1, ["the", "a", "an"].contains(w[0]) { w.removeFirst() }
        return w
    }
}

/// A book number inside a link or a catalogue id.
public enum ISBN {
    public static func find(in text: String?) -> String? {
        guard let text else { return nil }
        let runs = text.split { !$0.isASCII || !($0.isNumber || $0 == "X" || $0 == "x" || $0 == "-") }
        return runs.map { $0.replacingOccurrences(of: "-", with: "").uppercased() }.first(where: isValid)
    }

    static func isValid(_ s: String) -> Bool {
        let d = s.compactMap { $0 == "X" ? 10 : $0.wholeNumberValue }
        guard d.count == s.count else { return false }
        if s.count == 13 {
            guard !s.contains("X"), s.hasPrefix("978") || s.hasPrefix("979") else { return false }
            return d.enumerated().reduce(0) { $0 + $1.element * ($1.offset % 2 == 0 ? 1 : 3) } % 10 == 0
        }
        guard s.count == 10, !s.dropLast().contains("X") else { return false }
        return d.enumerated().reduce(0) { $0 + $1.element * (10 - $1.offset) } % 11 == 0
    }
}

/// Covers looked for and not found, kept on this device: Mira asks again after a few days, not
/// every time the collection opens.
public enum CoverMisses {
    private static let key = "mira.coverMisses"
    static let days = 4.0

    public static func isRecent(_ id: String, now: Date = Date(), in defaults: UserDefaults = .standard) -> Bool {
        guard let at = (defaults.dictionary(forKey: key)?[id] as? Double) else { return false }
        let age = now.timeIntervalSince1970 - at
        return age >= 0 && age < days * 86_400
    }

    public static func remember(_ id: String, now: Date = Date(), in defaults: UserDefaults = .standard) {
        let t = now.timeIntervalSince1970
        // Old ones go, so this never grows for good.
        var all = (defaults.dictionary(forKey: key) as? [String: Double] ?? [:]).filter { t - $0.value < days * 86_400 }
        all[id] = t
        defaults.set(all, forKey: key)
    }
}
