import Foundation
import MiraParse

/// What her own Claude key does when it's on (Design/feedback/smarter-mira.md): Ask Mira
/// (effort medium), the parse fallback, the group-by-meaning pass and the date-fill (effort low,
/// JSON-schema answers), and the Mira noticed and Plan my day sentences. Every job returns nil on
/// any problem, so the caller quietly does it on the device. A 401 is reported so Settings › AI
/// can say the key was turned down. Numbers in any sentence must come from Mira's own facts.
public struct ClaudeHelper: CloudHelper {
    let client: ClaudeClient
    /// Settings › What Ask may read. With People off, her people's names are never sent.
    public let readsNotes: Bool
    public let readsPeople: Bool
    let report: @Sendable (ClaudeProblem?) -> Void

    init(client: ClaudeClient, readsNotes: Bool, readsPeople: Bool, report: @escaping @Sendable (ClaudeProblem?) -> Void) {
        self.client = client
        self.readsNotes = readsNotes
        self.readsPeople = readsPeople
        self.report = report
    }

    private func run<T: Decodable & Sendable>(_ type: T.Type, system: String, text: String, schema: String,
                                              effort: ClaudeEffort) async -> T? {
        let r = await client.run(type, system: system, text: text, schema: Data(schema.utf8), effort: effort)
        switch r {
        case .answer(let v): report(nil); return v
        case .onDevice(let p): report(p); return nil
        }
    }

    // MARK: Parsing (effort low)

    static let lineSchema = #"{"type":"object","properties":{"kind":{"type":"string","enum":["task","event","note","mood"]},"project":{"type":"string"},"certainty":{"type":"integer"}},"required":["kind","project","certainty"],"additionalProperties":false}"#

    public func guessLine(_ line: String, projects: [String], people: [String]) async -> CloudLineGuess? {
        let names = readsPeople && !people.isEmpty ? "\nPeople: \(people.joined(separator: "; "))" : ""
        let text = "Projects: \(projects.isEmpty ? "none" : projects.joined(separator: "; "))\(names)\nLine: \(line)"
        return await run(CloudLineGuess.self, system: """
            You sort lines from a personal planner notebook, handwritten by its owner. Say what the line is: \
            a task is something to do; an event happens at a time with other people or at a place; a note is a \
            thought, idea or fact to keep; a mood is how the writer feels. Give the exact title of the project \
            from the list the line belongs to, or an empty string when none fits. Give certainty from 0 to 100, \
            and keep it low when unsure.
            """, text: text, schema: Self.lineSchema, effort: .low)
    }

    struct When: Decodable, Sendable { let when: String }
    static let whenSchema = #"{"type":"object","properties":{"when":{"type":"string"}},"required":["when"],"additionalProperties":false}"#

    public func guessWhen(_ line: String) async -> String? {
        await run(When.self, system: """
            You read lines from a personal planner notebook and say when each one happens. Answer with the date \
            or time words only, in plain short English such as "in may", "next saturday", "on dec 24", "at 3 pm", \
            "tomorrow at 9 am" or "christmas". Never answer with numbers for a year. Answer with an empty string \
            when the line names no date or time.
            """, text: "Line: \(line)", schema: Self.whenSchema, effort: .low)?.when
    }

    struct Join: Decodable, Sendable { let sameThought: Bool }
    static let joinSchema = #"{"type":"object","properties":{"sameThought":{"type":"boolean"}},"required":["sameThought"],"additionalProperties":false}"#

    public func sameThought(_ first: String, _ second: String) async -> Bool? {
        await run(Join.self, system: """
            Two lines were handwritten one under the other in a planner notebook. Most lines are separate items: \
            tasks, events, notes. Say they are the same thought only when the second line plainly continues the first.
            """, text: "First line: \(first)\nSecond line: \(second)", schema: Self.joinSchema, effort: .low)?.sameThought
    }

    // MARK: Words

    struct Words: Decodable, Sendable { let text: String }
    static let wordsSchema = #"{"type":"object","properties":{"text":{"type":"string"}},"required":["text"],"additionalProperties":false}"#

    public func answer(question: String, facts: [String]) async -> String? {
        guard !facts.isEmpty else { return nil }
        let text = "Question: \(question)\nFacts:\n" + facts.map { "- \($0)" }.joined(separator: "\n")
        let out = await run(Words.self, system: """
            You are Mira, a calm planner, answering the user about their own plans. Use only the facts given: \
            never add items, names, times, dates or numbers that are not in them. Write plain, short sentences \
            addressing the user as "you", and keep every item the facts list, with its time. Do not offer to \
            change anything.
            """, text: text, schema: Self.wordsSchema, effort: .medium)?.text
        return Wording.checked(out, facts: facts + [question])
    }

    public func sentence(task: String, facts: [String]) async -> String? {
        guard !facts.isEmpty else { return nil }
        let text = "\(task)\nFacts:\n" + facts.map { "- \($0)" }.joined(separator: "\n")
        let out = await run(Words.self, system: """
            You are Mira, a calm planner. Write one short, warm sentence in plain words for the user, addressing \
            them as "you". Use only the facts given, and every number exactly as given; add no other numbers.
            """, text: text, schema: Self.wordsSchema, effort: .low)?.text
        return Wording.checked(out, facts: facts)
    }
}
