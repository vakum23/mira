import SwiftUI
import MiraCore
import MiraDomain
import MiraDesign

/// While the welcome's sample things are still around: say they're a sample, and clear them in
/// one go (astrid, Dec 19). Only what the sample made is cleared; Undo brings it all back.
/// The × hides the card, with Undo; Settings › Data can still clear them.
struct SampleCard: View {
    @Environment(MiraSession.self) private var session

    var body: some View {
        let _ = session.revision
        if session.preferences.sampleCardClosed != true, session.queries.sampleLeft(session.preferences.sampleIDs) > 0 {
            let words = Text("These are sample things so you can see how Mira works.")
                .font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
            let clear = Button("Clear the sample") { SampleCard.clear(session) }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true)).fixedSize()
            HStack(alignment: .top, spacing: 12) {
                Fits {
                    HStack(spacing: 12) { words.lineLimit(1); Spacer(minLength: 8); clear }
                } narrow: {
                    VStack(alignment: .leading, spacing: 8) { words.fixedSize(horizontal: false, vertical: true); clear }
                }
                Button {
                    withAnimation(MiraTheme.Motion.ease) { session.preferences.sampleCardClosed = true }
                    session.show(Undo("Sample card hidden") { session.preferences.sampleCardClosed = false })
                } label: {
                    LineIcon(.close, size: 11).foregroundStyle(MiraTheme.faint).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain).padding(-8).accessibilityLabel("Hide the sample card")
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MiraTheme.line))
            .transition(.opacity)
        }
    }

    /// Clears what the sample made, with a toast to undo it.
    @MainActor static func clear(_ session: MiraSession) {
        let ids = session.preferences.sampleIDs ?? []
        withAnimation(MiraTheme.Motion.ease) { session.perform { $0.clearSample(ids).undo } }
    }
}
