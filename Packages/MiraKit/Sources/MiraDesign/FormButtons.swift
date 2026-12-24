import SwiftUI

/// Where a form's Cancel and main button go (build 14). iPhone and iPad: at the top, Cancel on
/// the left and the main button on the right (5.10, `FormSheetBar`). Mac: at the bottom right,
/// Cancel then the main button, as Mac windows put them (5.90). A form asks here rather than
/// deciding itself.
public enum FormButtons {
    /// True on iPhone and iPad, false on the Mac.
    public static func onTop(mac: Bool = MiraDevice.isMac) -> Bool { !mac }
    /// Whether a form sheet's bar hands its buttons to the foot: on a Mac, under a host that
    /// draws the foot. Without a host the bar keeps them, so a form never loses its buttons.
    public static func footed(mac: Bool = MiraDevice.isMac, host: Bool) -> Bool { !onTop(mac: mac) && host }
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
        .padding(.top, 10)
    }
}

/// A form sheet bar's buttons, handed up to the foot on a Mac.
struct FormSheetButtons: Equatable, @unchecked Sendable {
    let cancelWord: String
    let saveWord: String?
    let canSave: Bool
    let cancel: () -> Void
    let save: () -> Void
    static func == (a: Self, b: Self) -> Bool {
        a.cancelWord == b.cancelWord && a.saveWord == b.saveWord && a.canSave == b.canSave
    }
}

struct FormSheetButtonsKey: PreferenceKey {
    static var defaultValue: FormSheetButtons? { nil }
    static func reduce(value: inout FormSheetButtons?, nextValue: () -> FormSheetButtons?) { value = value ?? nextValue() }
}

extension EnvironmentValues {
    /// Set by `formFootHost`: a form sheet bar inside may hand its buttons to the foot.
    @Entry var formFootHost = false
}

extension View {
    /// On a Mac, draws the Cancel and Save of the `FormSheetBar` inside at the sheet's bottom
    /// right, under its fields (build 14, 5.90). iPhone and iPad keep them in the bar at the top.
    /// `miraSheet` puts one on every sheet; a sheet laid out without it adds its own.
    public func formFootHost(inset: CGFloat = 0) -> some View {
        modifier(FormFootHost(inset: inset))
    }
}

struct FormFootHost: ViewModifier {
    let inset: CGFloat
    @State private var buttons: FormSheetButtons?

    func body(content: Content) -> some View {
        if FormButtons.onTop() {
            content
        } else {
            VStack(spacing: 0) {
                content
                    .environment(\.formFootHost, true)
                    .onPreferenceChange(FormSheetButtonsKey.self) { buttons = $0 }
                if let b = buttons {
                    FormFoot {
                        Button(b.cancelWord, action: b.cancel)
                            .buttonStyle(MiraButtonStyle(kind: .ghost))
                            .fixedSize()
                            .miraShortcut(.cancelAction)
                        if let word = b.saveWord {
                            Button(word, action: b.save)
                                .buttonStyle(MiraButtonStyle(kind: .dark))
                                .fixedSize()
                                .disabled(!b.canSave)
                                .miraShortcut(.defaultAction)
                        }
                    }
                    .padding(.horizontal, inset)
                    .padding(.bottom, inset)
                }
            }
        }
    }
}
