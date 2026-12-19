import Foundation
import MiraCore

// MARK: - Her own Claude key (Design/feedback/smarter-mira.md)

/// The jobs her own Claude key can do. MiraServices makes the real one; it exists only while the
/// key is on in Settings › AI. Every method returns nil for "do it on this device instead": no
/// key, no network, a refusal, a 401, 429 or 529, or an answer that doesn't fit.
public protocol CloudHelper: Sendable {
    /// The kind and project for a line the rules were unsure of.
    func guessLine(_ line: String, projects: [String], people: [String]) async -> CloudLineGuess?
    /// The date or time words a line implies, in words the rules read ("next saturday"), or "".
    func guessWhen(_ line: String) async -> String?
    /// Whether the second handwritten line continues the first (the group-by-meaning pass).
    func sameThought(_ first: String, _ second: String) async -> Bool?
    /// Ask Mira's answer to a question, from the facts Mira found and nothing else.
    func answer(question: String, facts: [String]) async -> String?
    /// One plain sentence for Mira noticed or Plan my day, from the facts given.
    func sentence(task: String, facts: [String]) async -> String?
}

/// Claude's reading of one line: what it is, its project, how sure.
public struct CloudLineGuess: Codable, Sendable, Equatable {
    public var kind: String
    public var project: String
    public var certainty: Int
    public init(kind: String, project: String, certainty: Int) {
        self.kind = kind
        self.project = project
        self.certainty = certainty
    }
}

/// The line refiner when her key is on: Claude for the lines the rules were unsure of, and the
/// on-device refiner (or the rules) whenever Claude can't answer.
public struct CloudRefiner: LineRefiner {
    public let cloud: any CloudHelper
    public let fallback: any LineRefiner

    public init(cloud: any CloudHelper, fallback: any LineRefiner) {
        self.cloud = cloud
        self.fallback = fallback
    }

    public var isAvailable: Bool { true }

    public func refine(_ line: ParsedLine, context: ParseContext) async -> ParsedLine {
        if let g = await cloud.guessLine(line.source, projects: context.projects, people: context.people) {
            return LineMerge.merge(kind: g.kind, project: g.project, certainty: g.certainty, into: line, projects: context.projects)
        }
        return fallback.isAvailable ? await fallback.refine(line, context: context) : line
    }

    public func guessWhen(_ line: String, context: ParseContext) async -> String {
        if let w = await cloud.guessWhen(line) { return w }
        return fallback.isAvailable ? await fallback.guessWhen(line, context: context) : ""
    }
}

/// How a model's guess for a line is folded into the rules' reading. Shared by the on-device
/// model and Claude so both are held to the same caps.
public enum LineMerge {
    public static func merge(kind: String, project: String, certainty: Int, into line: ParsedLine, projects: [String]) -> ParsedLine {
        var out = line
        switch kind.lowercased() {
        case "task": out.kind = .task
        case "event": out.kind = line.startMinute == nil ? .task : .event
        case "note": out.kind = .note
        case "mood": out.kind = line.mood == nil ? .note : .mood
        default: break
        }
        // The model's project counts only when the line itself shares a word with it, so a
        // guess never ties "pricing??" to a project the line never mentions.
        if out.project == nil, let p = projects.first(where: { $0.caseInsensitiveCompare(project) == .orderedSame }),
           sharesWord(line.source, p) {
            out.project = p
        }
        // The model's certainty can raise a rules guess, but never past what the rules allow
        // for a question-marked line. A bare question ("pricing??") waits in Inbox.
        let modelConfidence = Double(min(100, max(0, certainty))) / 100
        let words = line.source.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).count
        let cap = line.source.contains("?") ? (words <= 2 ? 0.6 : 0.75) : 0.95
        out.confidence = max(line.confidence, min(modelConfidence, cap))
        out.needsModel = false
        return out
    }

    public static func sharesWord(_ line: String, _ project: String) -> Bool {
        let words = { (s: String) in Set(s.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 4 }) }
        return !words(line).isDisjoint(with: words(project))
    }
}

/// Every number a model writes must be one of Mira's own: a sentence with any other number is
/// thrown away and the rules' words are used instead.
public enum Wording {
    public static func numbers(in text: String) -> Set<String> {
        var out = Set<String>()
        var current = ""
        for ch in text {
            if ch.isNumber { current.append(ch) } else if !current.isEmpty { out.insert(current); current = "" }
        }
        if !current.isEmpty { out.insert(current) }
        return out
    }

    /// True when every number in `text` appears in `facts` (or the question).
    public static func keepsNumbers(_ text: String, facts: [String]) -> Bool {
        numbers(in: text).isSubset(of: numbers(in: facts.joined(separator: " ")))
    }

    /// The model's words when they are usable, else nil.
    public static func checked(_ text: String?, facts: [String]) -> String? {
        guard let t = text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty, keepsNumbers(t, facts: facts) else { return nil }
        return t
    }
}
