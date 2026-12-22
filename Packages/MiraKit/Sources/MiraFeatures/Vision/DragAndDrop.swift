import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// What Vision's rows carry when dragged (Mac review 15, prototype vision.js:204-215, :987,
/// :1025-1029, :577-581): a plain string naming the thing, so a drop knows what it got. Each drop
/// goes through Commands with an Undo toast; the tap paths (Plan…, Move to, the area picker)
/// stay for VoiceOver and iPhone.
enum VisionDrag {
    static let project = "mira.project:"
    static let area = "mira.area:"
    static let entry = "mira.entry:"

    static func payload(_ p: Project) -> String { project + p.id.uuidString }
    static func payload(_ a: Area) -> String { area + a.id.uuidString }
    static func payload(_ e: Entry) -> String { entry + e.id.uuidString }

    /// The id after `prefix`, for the first dropped string that has it.
    static func id(_ prefix: String, in items: [String]) -> String? {
        items.first { $0.hasPrefix(prefix) }.map { String($0.dropFirst(prefix.count)) }
    }
}

extension View {
    /// A drop target that lights up while something is over it.
    func visionDrop(_ over: Binding<Bool>, radius: CGFloat = MiraTheme.Metrics.cardRadius,
                    action: @escaping ([String]) -> Bool) -> some View {
        self
            .overlay {
                if over.wrappedValue {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(MiraTheme.accent, lineWidth: 2)
                        .allowsHitTesting(false)
                }
            }
            .dropDestination(for: String.self) { items, _ in action(items) } isTargeted: { over.wrappedValue = $0 }
    }
}

/// Move up / Move down for `item` among `list`, each through `move(item, list, before)`.
@MainActor func reorderMoves<T: AnyObject>(_ item: T, in list: [T], move: @escaping (T, [T], T?) -> Void) -> ReorderMoves {
    func step(_ n: Int) -> (() -> Void)? {
        let t = Commands.neighbour(list, of: item, by: n)
        guard t.ok else { return nil }
        return { move(item, list, t.before) }
    }
    return ReorderMoves(up: step(-1), down: step(1))
}
