import SwiftUI
import MiraDesign

/// What a Mira window offers its menus (Mac review 19). RootView publishes it with
/// `focusedSceneValue` while its shell is on screen with nothing over it; the menus read it with
/// `@FocusedValue`, so they act on the key window only and grey out under a sheet, during the
/// welcome, or with no window open.
public struct MiraWindowActions {
    public let place: Place
    /// Opens a place; Search opens as a quick sheet over the page she's on (Q30).
    public let go: (Place) -> Void
    /// What ⌘N adds on this page ("New project"), and doing it (build 10).
    public let addLabel: String
    public let add: () -> Void
    /// Add anything: ⇧⌘N.
    public let addAnything: () -> Void
    /// Back to where you were, from Search, Inbox or Settings (Esc); nil elsewhere.
    public let back: (() -> Void)?
}

extension FocusedValues {
    @Entry public var miraWindow: MiraWindowActions?
}

/// The Mac window's sizes: it opens at the prototype's 1440 × 900 where the screen has room, and
/// never gets narrower than the title bar (wordmark, six places, search, Inbox, Add, monogram).
public enum MacWindow {
    public static let minWidth: CGFloat = 1060
    public static let minHeight: CGFloat = 680
    public static let idealWidth: CGFloat = 1440
    public static let idealHeight: CGFloat = 900
}

#if os(macOS)
/// The Mac's menus: Mira › Settings… (⌘,), File › the page's New… (⌘N) and Add anything… (⇧⌘N),
/// and the Go menu, all read from `Place`'s one table.
/// Undo and Redo stay in Edit, where AppKit puts them: Mira registers each change's Undo with the
/// window's undo manager (see `MiraSession.undoManager`).
public struct MiraMenus: Commands {
    @FocusedValue(\.miraWindow) private var window

    public init() {}

    public var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("\(window?.addLabel ?? "New item")…") { window?.add() }
                .shortcut(Place.addShortcut)
                .disabled(window == nil)
            Button("Add anything…") { window?.addAnything() }
                .shortcut(Place.addAnythingShortcut)
                .disabled(window == nil)
        }
        // Settings… (⌘,) in the menu named after the app, as Mac apps have it (build 14, 5.86).
        CommandGroup(replacing: .appSettings) {
            Button(Place.settingsMenuTitle) { window?.go(.settings) }
                .shortcut(Place.settings.shortcut)
                .disabled(window == nil)
        }
        CommandMenu("Go") {
            ForEach(Place.goMenu) { p in
                if p == .search { Divider() }
                Button(p.menuTitle) { window?.go(p) }
                    .shortcut(p.shortcut)
                    .disabled(window == nil)
            }
            Divider()
            Button("Back") { window?.back?() }
                .keyboardShortcut(.escape, modifiers: [])
                .disabled(window?.back == nil)
        }
    }
}
#endif
