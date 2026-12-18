import Foundation

/// What a domain command hands back so the toast can offer Undo.
///
/// Every command that changes data returns one. `message` is the toast text,
/// such as "Moved to Friday", and `revert` puts everything back.
public struct Undo: Sendable {
    public let message: String
    public let revert: @MainActor @Sendable () throws -> Void

    public init(_ message: String, revert: @escaping @MainActor @Sendable () throws -> Void) {
        self.message = message
        self.revert = revert
    }

    /// One Undo that reverts several changes, newest first.
    public static func combined(_ message: String, _ parts: [Undo]) -> Undo {
        Undo(message) {
            for part in parts.reversed() { try part.revert() }
        }
    }
}
