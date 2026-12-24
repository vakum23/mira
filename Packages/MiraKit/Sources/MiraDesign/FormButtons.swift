import SwiftUI

/// Where a form's Cancel and main button go (build 14). iPhone and iPad: at the top, Cancel on
/// the left and the main button on the right (5.10). Mac: at the bottom right, Cancel then the
/// main button, as Mac windows put them (5.90). A form asks here rather than deciding itself.
public enum FormButtons {
    /// True on iPhone and iPad, false on the Mac.
    public static func onTop(mac: Bool = MiraDevice.isMac) -> Bool { !mac }
}

/// The Mac's foot of a form: its buttons at the bottom right, Cancel first, the main one last.
public struct FormFoot<Content: View>: View {
    let content: Content
    public init(@ViewBuilder _ content: () -> Content) { self.content = content() }
    public var body: some View {
        HStack(spacing: 10) {
            Spacer(minLength: 0)
            content
        }
        .padding(.top, 6)
    }
}
