import Foundation
import MiraCore
import MiraModel

extension Commands {
    /// Gives a page its heading, when she asks for one. A typed line is never a heading by
    /// itself (UX review N3: the first line became one and was never read).
    public func setHeading(_ text: String, on page: Page) -> Undo {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, page.heading == nil else { return Undo("Nothing added") {} }
        let before = (page.typedText, page.updatedAt)
        let rest = page.typedText ?? ""
        page.typedText = rest.isEmpty ? "# " + t : "# " + t + "\n" + rest
        page.updatedAt = Date()
        try? context.save()
        return Undo("Heading added") { [self] in
            (page.typedText, page.updatedAt) = before
            try self.context.save()
        }
    }
}
