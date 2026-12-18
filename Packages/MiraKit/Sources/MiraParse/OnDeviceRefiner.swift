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

    static func sharesWord(_ line: String, _ project: String) -> Bool {
        let words = { (s: String) in Set(s.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 4 }) }
        return !words(line).isDisjoint(with: words(project))
    }
}
#endif
