import SwiftUI
import MiraCore

/// Dark or black emoji (a chess pawn, paw prints, dark hands, a clapperboard) all but vanished
/// on dark cards (UI review 42). In dark mode every emoji in a title sits on a faint round plate
/// with a soft light edge, as the people avatars already do. Light mode draws exactly as before.
///
/// Use `EmojiTitle(title)` where a title was `Text(title.emojiSpaced)`, or `EmojiTitle(line,
/// spaced: false)` for a sentence that has a title inside it.
public struct EmojiTitle: View {
    let text: String
    @Environment(\.colorScheme) private var scheme

    /// - Parameter spaced: `true` for a title (as `emojiSpaced` draws it), `false` for words as they are.
    public init(_ text: String, spaced: Bool = true) {
        self.text = spaced ? text.emojiSpaced : text
    }

    public var body: some View {
        if scheme == .dark, EmojiRuns.ranges(in: text).isEmpty == false {
            EmojiRuns.marked(text).textRenderer(EmojiPlateRenderer())
        } else {
            Text(text)
        }
    }
}

/// Marks a run of text as an emoji, so the renderer can light it.
struct EmojiMark: TextAttribute {}

/// Where the pictures are in a string.
public enum EmojiRuns {
    /// The ranges of the emoji clusters in `text`, neighbours joined.
    public static func ranges(in text: String) -> [Range<String.Index>] {
        var out: [Range<String.Index>] = []
        var i = text.startIndex
        while i < text.endIndex {
            let next = text.index(after: i)
            if text[i].isEmojiPicture {
                if let last = out.last, last.upperBound == i { out[out.count - 1] = last.lowerBound..<next } else { out.append(i..<next) }
            }
            i = next
        }
        return out
    }

    /// The text with every emoji run marked.
    static func marked(_ text: String) -> Text {
        var out = Text(verbatim: "")
        var at = text.startIndex
        for r in ranges(in: text) {
            let pic = Text(verbatim: String(text[r])).customAttribute(EmojiMark())
            out = Text("\(out)\(Text(verbatim: String(text[at..<r.lowerBound])))\(pic)")
            at = r.upperBound
        }
        return Text("\(out)\(Text(verbatim: String(text[at...])))")
    }
}

/// Draws each marked emoji on a faint plate of the ink colour, with a soft edge of it.
struct EmojiPlateRenderer: TextRenderer {
    var displayPadding: EdgeInsets { EdgeInsets(top: 3, leading: 3, bottom: 3, trailing: 3) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            for run in line {
                guard run[EmojiMark.self] != nil else { context.draw(run); continue }
                let r = run.typographicBounds.rect
                let side = max(r.width, r.height) * 0.92
                let plate = CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side)
                context.fill(Circle().path(in: plate), with: .color(MiraTheme.ink.opacity(0.16)))
                var lit = context
                lit.addFilter(.shadow(color: MiraTheme.ink.opacity(0.55), radius: 1.2))
                lit.draw(run)
            }
        }
    }
}

extension Character {
    /// Drawn as a colour picture: an emoji, not a plain digit, # or *, which are emoji only in part.
    var isEmojiPicture: Bool {
        guard let first = unicodeScalars.first, first.properties.isEmoji else { return false }
        return first.properties.isEmojiPresentation || unicodeScalars.contains { $0.value == 0xFE0F } || first.value >= 0x1F000
    }
}
