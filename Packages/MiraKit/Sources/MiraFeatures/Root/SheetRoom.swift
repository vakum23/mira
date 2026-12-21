import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The room a sheet has for a list, so its buttons stay on screen: the smallest iPhone showed the
/// rows and cut off "Add to Mira" under them. Taller screens get up to `most`.
struct SheetRows<Content: View>: View {
    /// What the sheet needs besides the rows: its title, picture and buttons.
    let besides: CGFloat
    let most: CGFloat
    @ViewBuilder let content: () -> Content
    /// The words above and below grow with larger text.
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    var body: some View {
        let room = min(most, max(140, Self.screenHeight - besides * max(1, scale)))
        ScrollView { content() }
            .scrollBounceBehavior(.basedOnSize)
            .frame(minHeight: min(170, room), maxHeight: room)
    }

    @MainActor private static var screenHeight: CGFloat {
        #if os(iOS)
        // The app's own window, so Split View and a resized window count.
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        return scene?.coordinateSpace.bounds.height ?? 667
        #else
        return 900
        #endif
    }
}
