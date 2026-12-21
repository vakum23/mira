import Foundation
import MiraCore
import MiraModel
import MiraParse

/// One thing Mira took from what was said on the Watch, as its "Mira heard" screen shows it (Q27).
public struct HeardThing: Identifiable, Sendable {
    public let id = UUID()
    public let title: String
    /// Mira's guess, in the words of the phone's voice capture.
    public let guess: String
    let parsed: ParsedLine
}

extension Queries {
    /// What was said, split and read the way the phone's voice capture reads it.
    public func heard(_ speech: String, today: LocalDay) -> [HeardThing] {
        let context = parseContext(day: today)
        return VoiceSplitter.lines(speech).map { line in
            let p = RuleParser.parse(line, context: context)
            return HeardThing(title: p.title.isEmpty ? p.source : p.title, guess: p.suggestionLabel(today: today), parsed: p)
        }
    }
}

extension Commands {
    /// Files what the "Mira heard" screen lists, as the phone's voice capture does. One Undo.
    public func file(heard things: [HeardThing]) -> Undo { fileCaptured(things.map(\.parsed)).1 }
}
