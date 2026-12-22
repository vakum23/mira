import Foundation
import MiraModel

/// What the notebook's Parse button says for a page.
public enum ParseState: Equatable, Sendable {
    /// Nothing written: a quiet Parse that can't be tapped, never "Parsed" (UX review W18).
    case blank
    /// Something new to read.
    case new
    /// Everything on it has been read.
    case parsed
}

extension Page {
    public var parseState: ParseState {
        if isUntouched { return .blank }
        return hasUnparsedChanges ? .new : .parsed
    }
}
