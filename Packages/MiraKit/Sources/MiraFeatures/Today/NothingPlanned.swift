import SwiftUI
import MiraCore
import MiraDesign

/// An empty day on Today's Schedule and Calendar's day: "Nothing planned.", and on today a button
/// that opens today's page (build 14, 5.72). Before, it told her to write on her page, with no
/// way there.
struct NothingPlanned: View {
    let day: LocalDay
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace

    static let words = "Nothing planned."
    static let button = "Write on today’s page"

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PencilNote(Self.words, size: 19)
            if day == today {
                Button(Self.button) {
                    if let page = session.queries.page(on: today) { session.opening = .page(page.id) }
                    openPlace(.notebook)
                }
                .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            }
        }
    }
}
