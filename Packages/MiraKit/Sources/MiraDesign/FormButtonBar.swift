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

struct FormButtonBar<Bar: View>: ViewModifier {
    let bar: Bar
    func body(content: Content) -> some View {
        #if os(macOS)
        VStack(spacing: 0) {
            content.frame(maxHeight: .infinity)
            bar
        }
        #else
        content.safeAreaInset(edge: .bottom) { bar }
        #endif
    }
}
