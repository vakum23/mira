import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// The item sheet's one finish button, "Read it" or "Watched it", which asks the same "Mark as
/// finished?" as Today. Hidden once it's finished, or when its collection has no finish tag.
struct FinishItemButton: View {
    let item: CollectionItem
    @Environment(MiraSession.self) private var session
    @State private var asking = false

    var body: some View {
        // A stack that is always there, so the question's sheet isn't torn down with the button.
        VStack(spacing: 0) {
            if let tag = session.queries.finishTag(for: item) {
                Button { asking = true } label: {
                    HStack(spacing: 6) { LineIcon(.check, size: 12); Text(FinishWords.button(tag: tag, type: item.itemType)).lineLimit(1) }
                }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            }
        }
        .sheet(isPresented: $asking) {
            // The same words as Today's (WhereDidYouStopSheet).
            ConfirmSheet(title: "Mark as finished?",
                         message: "Your \(item.collection?.finishTag.map { "“\($0)” tag" } ?? "finish tag") goes on it.",
                         confirmLabel: "Mark as finished", danger: false) {
                guard session.queries.finishTag(for: item) != nil else { return }
                session.perform { $0.finish(item, on: session.today) ?? Undo("Already finished") {} }
            }
        }
        .sensoryFeedback(.success, trigger: item.isDone) { !$0 && $1 }
    }
}

/// The stamp on a finished thing's cover: "READ · Dec 17", at a tilt (prototype `.ci-stamp`). It
/// slams down when she finishes it here.
struct FinishStamp: View {
    let item: CollectionItem
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if item.isDone, let tag = item.collection?.finishTag {
                VStack(spacing: 1) {
                    Text(tag.uppercased()).font(MiraTheme.Fonts.inter(9).weight(.bold)).tracking(1.2)
                    if let f = item.finishedAt {
                        Text(f.formatted(.dateTime.month(.abbreviated).day())).font(MiraTheme.Fonts.serifItalic(15))
                    }
                }
                .lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(MiraTheme.accentInk)
                .padding(.horizontal, 9).padding(.vertical, 5)
                .frame(maxWidth: 92)
                .background(MiraTheme.card.opacity(0.94), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(MiraTheme.accent, lineWidth: 2))
                .rotationEffect(.degrees(-10))
                .transition(reduceMotion ? .opacity : .scale(scale: 2.2).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : MiraTheme.Motion.pop, value: item.isDone)
        .allowsHitTesting(false)
        // "Finished Dec 17" beside the cover says it.
        .accessibilityHidden(true)
    }
}
