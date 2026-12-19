import SwiftUI
import MiraCore
import MiraDomain
import MiraDesign
import MiraServices

/// "Mira noticed": at most one line a day, from her own numbers. Shows nothing on most days.
/// The × hides it until tomorrow; Settings › Nudges turns each kind off.
struct NoticedLine: View {
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    @AppStorage("mira.noticedHidden") private var hiddenOn = ""
    /// Her Claude key's wording of the line, when it's on; numbers always Mira's own.
    @State private var worded: [String: String] = [:]

    var body: some View {
        let _ = session.revision
        if hiddenOn != today.iso,
           let n = session.queries.noticed(today: today, weekStart: session.weekStart,
                                           off: NudgePreferences.load().noticedOffKinds) {
            HStack(alignment: .top, spacing: 10) {
                Orb(size: 16, breathes: false).padding(.top, 2)
                VStack(alignment: .leading, spacing: 2) {
                    Kicker("Mira noticed", color: MiraTheme.accentInk)
                    Text(worded[n.text] ?? n.text).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .task(id: n.text) {
                            if worded[n.text] == nil, let w = await CloudSentence.noticed(n.text, cloud: session.cloud) { worded[n.text] = w }
                        }
                }
                Spacer(minLength: 8)
                // Hide, with Undo (the same rule as every dismiss on Today).
                Button {
                    withAnimation(MiraTheme.Motion.ease) { hiddenOn = today.iso }
                    session.show(Undo("Hidden until tomorrow") { hiddenOn = "" })
                } label: {
                    LineIcon(.close, size: 11).foregroundStyle(MiraTheme.faint).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain).padding(-8).accessibilityLabel("Hide until tomorrow")
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.accent2.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MiraTheme.accent2.opacity(0.35)))
            .accessibilityElement(children: .combine)
            .transition(.opacity)
        }
    }
}
