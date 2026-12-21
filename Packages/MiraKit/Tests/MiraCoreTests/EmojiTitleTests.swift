import Testing
@testable import MiraCore

@Suite("Titles that start with an emoji")
struct EmojiTitleTests {
    @Test func aLeadingEmojiGetsAGap() {
        #expect("🌤morning routine".emojiSpaced == "🌤 morning routine")
        #expect("🌙night routine".emojiSpaced == "🌙 night routine")
        #expect("❤️yoga".emojiSpaced == "❤️ yoga")
        #expect("👩‍💻📚study".emojiSpaced == "👩‍💻📚 study")
        #expect("🎂30th birthday".emojiSpaced == "🎂 30th birthday")
    }

    @Test func otherTitlesAreLeftAlone() {
        for t in ["🌙 night routine", "lunch", "9am call", "#1 fan", "🌙", "", "dinner 🍝", "🎉!"] { #expect(t.emojiSpaced == t) }
    }
}
