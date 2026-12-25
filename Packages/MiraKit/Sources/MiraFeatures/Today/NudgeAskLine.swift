import SwiftUI
import MiraCore
import MiraServices
import MiraDesign

/// The notifications question, asked with its reason (build 14, spec 5.11). Today shows one line
/// once there is something Mira would nudge her about; iOS's own question comes only when she
/// taps Allow nudges. Not now hides the line on this device; Settings › Nudges still offers it.
struct NudgeAskLine: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @AppStorage("mira.nudgeAskDismissed") private var dismissed = false
    @State private var notAsked = false

    var body: some View {
        let _ = session.revision
        // Planned only while the question is still open: most days this is never read.
        let planned = notAsked && !dismissed ? (connections?.nudges?.plan() ?? []) : []
        Group {
            if NudgeAsk.shows(notAsked: notAsked, dismissed: dismissed, planned: planned) {
                HStack(alignment: .top, spacing: 10) {
                    Orb(size: 16, breathes: false).padding(.top, 2)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(NudgeAsk.line(planned)).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        FlowLayout(spacing: 8) {
                            Button(NudgeAsk.allow) {
                                Task {
                                    _ = await connections?.nudges?.scheduler.requestAccess()
                                    notAsked = await connections?.nudges?.scheduler.access() == .notAsked
                                    await connections?.nudges?.replan()
                                }
                            }
                            .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                            Button(NudgeAsk.notNow) { withAnimation(MiraTheme.Motion.ease) { dismissed = true } }
                                .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(MiraTheme.accent2.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MiraTheme.accent2.opacity(0.35)))
                .transition(.opacity)
            }
        }
        // Read from iOS each time Today shows: she may have answered in Settings.
        .task { notAsked = await connections?.nudges?.scheduler.access() == .notAsked }
    }
}
