import SwiftUI

extension View {
    /// A form's Cancel and Save bar under its scrolling fields. On iPhone and iPad it rides over
    /// the scroll view's bottom edge (`safeAreaInset`), so it stays above the keyboard. On a Mac it
    /// sits below the scroll view instead: there the scroll view is an AppKit view, which takes
    /// clicks ahead of SwiftUI drawn over it, so a click on Cancel opened the alert list under it
    /// (build 14, 5.82).
    public func formButtonBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        modifier(FormButtonBar(bar: bar()))
    }
}

extension EnvironmentValues {
    /// Set by `miraSheet`: an iPhone card sheet, which shows a form at the form's own height, and an
    /// iPad sheet whose form is taller than the screen. The form scrolls under its bar.
    @Entry var inCardSheet = false
}

struct FormButtonBar<Bar: View>: ViewModifier {
    let bar: Bar
    @Environment(\.inCardSheet) private var inCardSheet
    func body(content: Content) -> some View {
        #if os(macOS)
        VStack(spacing: 0) {
            content.frame(maxHeight: .infinity)
            bar
        }
        #else
        // A small card form that is just a stack of fields scrolls once it is taller than the
        // room it has (the largest text sizes, or the keyboard up), so the bar stays on screen:
        // at the largest size New collection ran off the foot with no Create (build 14, 5.10).
        // At its own height the scroll view is as tall as the form and never moves; a full-height
        // form (New event) scrolls by itself. One copy of the form only: a second, swapped in as
        // it grew, lost what was typed into the first.
        if inCardSheet {
            ScrollView { content }
                .scrollBounceBehavior(.basedOnSize)
                .safeAreaInset(edge: .bottom) { bar }
        } else {
            content.safeAreaInset(edge: .bottom) { bar }
        }
        #endif
    }
}
