#if canImport(FoundationModels)
import Foundation
import FoundationModels
import MiraCore

/// The model's typed answer for one line, filled by guided generation.
@available(iOS 26, macOS 26, *)
@Generable
struct LineGuess {
    @Generable
    enum Kind {
        case task, event, note, mood
    }

    @Guide(description: "What the line is. A task is something to do. An event happens at a time with other people or at a place. A note is a thought, idea or fact to keep. A mood is how the writer feels.")
    var kind: Kind

    @Guide(description: "The exact title of the project from the list that this line belongs to, or an empty string when none fits.")
    var project: String

    @Guide(description: "How sure you are, from 0 to 100.", .range(0...100))
    var certainty: Int
}

/// When a line happens, in words the rules read. Mira resolves the date herself.
@available(iOS 26, macOS 26, *)
@Generable
struct DateGuess {
    @Guide(description: "The date or time words the line implies, such as \"in may\", \"next saturday\", \"on dec 24\", \"at 3 pm\", or an empty string when it implies none.")
    var when: String
}

/// Apple's on-device model through the Foundation Models framework. Nothing leaves the device.
@available(iOS 26, macOS 26, *)
public struct OnDeviceRefiner: LineRefiner {
    public init() {}

    public var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    public func refine(_ line: ParsedLine, context: ParseContext) async -> ParsedLine {
        let instructions = """
        You sort lines from a personal planner notebook. Each line was handwritten by its owner. \
        Answer only about the line you are given. Keep guesses modest: when unsure, say so with low certainty.
        """
        let projects = context.projects.isEmpty ? "none" : context.projects.joined(separator: "; ")
        let prompt = """
        Projects: \(projects)
        Line: \(line.source)
        """
        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(to: prompt, generating: LineGuess.self)
            return merge(response.content, into: line, projects: context.projects)
        } catch {
            return line
        }
    }

    func merge(_ guess: LineGuess, into line: ParsedLine, projects: [String]) -> ParsedLine {
        var out = line
        switch guess.kind {
        case .task: out.kind = .task
        case .event: out.kind = line.startMinute == nil ? .task : .event
        case .note: out.kind = .note
        case .mood: out.kind = line.mood == nil ? .note : .mood
        }
        // The model's project counts only when the line itself shares a word with it, so a
        // guess never ties "pricing??" to a project the line never mentions.
        if out.project == nil, let p = projects.first(where: { $0.caseInsensitiveCompare(guess.project) == .orderedSame }),
           Self.sharesWord(line.source, p) {
            out.project = p
        }
        // The model's certainty can raise a rules guess, but never past what the rules allow
        // for a question-marked line.
        let modelConfidence = Double(guess.certainty) / 100
        // A bare question ("pricing??") waits in Inbox: there is nothing to file it by.
        let words = line.source.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).count
        let cap = line.source.contains("?") ? (words <= 2 ? 0.6 : 0.75) : 0.95
        out.confidence = max(line.confidence, min(modelConfidence, cap))
        out.needsModel = false
        return out
    }

    public func guessWhen(_ line: String, context: ParseContext) async -> String {
        let instructions = """
        You read lines from a personal planner notebook and say when each one happens. Answer with the \
        date or time words only, in plain short English such as "in may", "next saturday", "on dec 24", \
        "at 3 pm", "tomorrow at 9 am" or "christmas". Never answer with numbers for a year. Answer with \
        an empty string when the line names no date or time.
        """
        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(to: "Line: \(line)", generating: DateGuess.self)
            return response.content.when
        } catch {
            return ""
        }
    }

    static func sharesWord(_ line: String, _ project: String) -> Bool {
        let words = { (s: String) in Set(s.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 4 }) }
        return !words(line).isDisjoint(with: words(project))
    }
}
#endif

#if canImport(FoundationModels)
/// The model's answer to "is the second line the rest of the first?".
@available(iOS 26, macOS 26, *)
@Generable
struct JoinGuess {
    @Guide(description: "True only when the second line finishes the same sentence or thought as the first, so the two are one item.")
    var sameThought: Bool
}

/// Asks the on-device model whether two handwritten lines are one thought. Used by `LineGrouper`
/// only for pairs the layout and words can't settle. Nothing leaves the device.
@available(iOS 26, macOS 26, *)
public enum OnDeviceJoinJudge {
    public static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    public static func sameThought(_ first: String, _ second: String) async -> Bool {
        let session = LanguageModelSession(instructions: """
        Two lines were handwritten one under the other in a planner notebook. Most lines are separate \
        items: tasks, events, notes. Say they are the same thought only when the second line plainly \
        continues the first.
        """)
        let prompt = "First line: \(first)\nSecond line: \(second)"
        return (try? await session.respond(to: prompt, generating: JoinGuess.self).content.sameThought) ?? false
    }
}
#endif
