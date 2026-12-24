import SwiftUI
import Testing
@testable import MiraDesign

/// Build 14, 5.99: a long title (about 80 letters) in a row shows whole, on the smallest iPhone up
/// to the iPad and at every text size, from the default to the largest. Three lines are the cap at
/// the default size and smaller; above it there's none, so nothing is cut.
@MainActor
@Suite("Own words fit", .serialized)
struct OwnWordsFitTests {
    static let title = "Ask the venue about the long table, the heaters, parking and the late finish fee"

    @Test func theTitleIsAboutEightyLetters() {
        #expect(Self.title.count >= 78)
        #expect(OwnWordsLimit.limit(3, .large) == 3 && OwnWordsLimit.limit(2, .small) == 2)
        #expect(OwnWordsLimit.limit(3, .xLarge) == nil)
        #expect(OwnWordsLimit.limit(3, .accessibility5) == nil)
    }

    @Test("An 80-letter title in a row shows whole at every width and text size")
    func aLongTitleShowsWhole() {
        var f = Findings(component: "ownWords")
        // A row's check or dot, its chevron and the card's sides don't grow with the text.
        let chrome: CGFloat = 32 + 20 + 40 + 24
        Host.grid(chrome: chrome) { w, size, scheme, room in
            guard scheme == .light else { return }
            for font in [MiraTheme.Fonts.serif(15.5), MiraTheme.Fonts.inter(14).weight(.medium)] {
                let row = Host.lay(Text(Self.title).font(font).ownWords(), room: room, size: size, scheme: scheme)
                let whole = Host.lay(Text(Self.title).font(font).fixedSize(horizontal: false, vertical: true),
                                     room: room, size: size, scheme: scheme)
                f.check(row.size.height >= whole.size.height - 2, "title cut off", w: w, size: size,
                        "row \(row.size.height) tall, the words need \(whole.size.height)")
            }
            let quiet = Host.lay(Text("in Inbox · from Tuesday's page").font(MiraTheme.Fonts.inter(11)).quietWords(),
                                 room: room, size: size, scheme: scheme)
            let quietWhole = Host.lay(Text("in Inbox · from Tuesday's page").font(MiraTheme.Fonts.inter(11)).fixedSize(horizontal: false, vertical: true),
                                      room: room, size: size, scheme: scheme)
            f.check(quiet.size.height >= quietWhole.size.height - 2, "quiet line cut off", w: w, size: size,
                    "\(quiet.size.height) vs \(quietWhole.size.height)")
        }
        f.report()
    }
}
