import Foundation
import MiraCore

extension AskEngine {
    /// How many things of a list Siri reads out before it says how many more there are.
    static let spokenLines = 6

    /// The answer to a question put to Siri ("Ask Mira"): the same answer Ask gives, as plain
    /// sentences to hear. It only answers. A change ("move gym to Friday") needs a yes in the
    /// app, so it says where to go and changes nothing.
    public func spoken(_ question: String) -> String {
        let a = answer(question)
        if let action = a.action {
            if case .add = action { return "I can only answer questions here. To add something, say “Add to Mira”." }
            return "I can only answer questions here. Ask me that in the app, and I’ll check with you first."
        }
        if a.plansDay, let plan = planToday() {
            let first = ListFormatter.localizedString(byJoining: plan.keep.map(\.title))
            return "Today has \(plan.open) things and room for about \(plan.room). Start with \(first). Open Mira to move the rest."
        }
        let lines = a.text.split(separator: "\n").map(String.init)
        let listed = lines.filter { $0.hasPrefix("• ") }.map { String($0.dropFirst(2)) }
        guard !listed.isEmpty else { return a.text }
        var said = lines.filter { !$0.hasPrefix("• ") } + listed.prefix(Self.spokenLines).map(Self.sentence)
        let more = max(0, listed.count - Self.spokenLines) + (a.more?.count ?? 0)
        if more > 0 { said.append("And \(more) more in Mira.") }
        return said.joined(separator: " ")
    }

    private static func sentence(_ s: String) -> String {
        s.last.map { ".!?".contains($0) } == true ? s : s + "."
    }
}
