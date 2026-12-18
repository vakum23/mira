import Foundation

/// What a domain command hands back so the toast can offer Undo.
///
/// Every command that changes data returns one. `message` is the toast text,
/// such as "Moved to Friday", and `revert` puts everything back.
@MainActor
public struct Undo {
    public let message: String
    public let revert: @MainActor () throws -> Void

    public init(_ message: String, revert: @escaping @MainActor () throws -> Void) {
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
