import Foundation

/// Colours that belong to the thing, not to its place in a list (QA, Dec 21: deleting an area
/// recoloured the ones left). Each id starts at a slot read from its own bytes; when two want
/// the same slot, the one earlier in `ids` keeps it and the other takes the next free one, so a new
/// area moves another's colour only when it lands on that one's slot.
/// Pass every id that has ever been coloured (archived and deleted ones too), so removing one
/// moves no one else.
public enum StableTones {
    public static func assign(_ ids: [UUID], count: Int) -> [UUID: Int] {
        guard count > 0 else { return [:] }
        var out: [UUID: Int] = [:]
        var taken = Set<Int>()
        for id in ids {
            let start = slot(id, count: count)
            // The next free slot from its own; with every slot used, its own.
            let n = (0..<count).map { (start + $0) % count }.first { !taken.contains($0) } ?? start
            out[id] = n
            taken.insert(n)
        }
        return out
    }

    /// A fixed slot from the id's bytes (FNV-1a), the same on every device and every launch.
    public static func slot(_ id: UUID, count: Int) -> Int {
        var h: UInt32 = 2_166_136_261
        withUnsafeBytes(of: id.uuid) { for b in $0 { h = (h ^ UInt32(b)) &* 16_777_619 } }
        return Int(h % UInt32(count))
    }
}

/// The one way a delete toast reads (QA, Dec 21: "Area deleted", "‹name› deleted" and
/// "Deleted ‹name› and 3 tasks" said the same thing three ways): "Deleted ‹name›", then what
/// went with it, then "· in Trash" when Trash can bring it back.
public enum DeletedToast {
    public static func words(_ name: String, with also: String? = nil, inTrash: Bool = true) -> String {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var s = "Deleted \(n.isEmpty ? "it" : n)"
        if let also, !also.isEmpty { s += " and \(also)" }
        return inTrash ? s + " · in Trash" : s
    }

    /// "3 tasks", "1 tracker".
    public static func count(_ n: Int, _ one: String, _ many: String) -> String {
        "\(n) \(n == 1 ? one : many)"
    }
}

/// A few lines as VoiceOver should read them: each line its own sentence, so two lines don't run
/// into one word ("before" + "ask" read as "beforeask", QA Q16).
public enum SpokenLines {
    public static func read(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { line in
                guard let last = line.last else { return line }
                return ".!?:;,…".contains(last) ? line : line + "."
            }
            .joined(separator: " ")
    }
}
