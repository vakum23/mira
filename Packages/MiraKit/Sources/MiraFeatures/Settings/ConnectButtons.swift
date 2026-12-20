import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import MiraServices
import MiraDesign

/// "Connect calendars", or, once she has said no (asking again does nothing), where to turn
/// it on, with a button that opens Mira's page in iOS Settings. Used on the Calendar, in its
/// sheet and in Settings, so the three never disagree.
struct ConnectCalendarButton: View {
    @Environment(Connections.self) private var connections: Connections?

    var body: some View {
        let _ = connections?.revision
        if connections?.calendar.wasRefused == true {
            OffInSettings(text: "Calendar is off for Mira. Turn on Full Access in Settings › Mira › Calendars.",
                          mac: "Calendar is off for Mira. Turn it on in System Settings › Privacy & Security › Calendars.",
                          pane: "Privacy_Calendars")
        } else {
            Button("Connect calendars") { Task { await connections?.connectCalendar() } }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
    }
}

/// A line saying a permission is off, and a button to Mira's page in iOS Settings, or on the
/// Mac to the System Settings pane that holds it (settings architect 4).
struct OffInSettings: View {
    /// Notifications, written once for each device (Mac review 14).
    static let notificationsPage = "x-apple.systempreferences:com.apple.Notifications-Settings.extension"

    let text: String
    /// The Mac's words and its Privacy & Security pane (e.g. "Privacy_Calendars").
    var mac: String? = nil
    var pane: String? = nil
    /// A Mac System Settings page outside Privacy & Security, as a whole URL (Notifications).
    var macURL: String? = nil
    @Environment(\.openURL) private var openURL

    private var words: String {
        #if os(macOS)
        mac ?? text
        #else
        text
        #endif
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(words).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                .fixedSize(horizontal: false, vertical: true)
            #if os(iOS)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            #elseif os(macOS)
            if let url = URL(string: macURL ?? pane.map { "x-apple.systempreferences:com.apple.preference.security?\($0)" } ?? "") {
                Button("Open System Settings") { openURL(url) }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            }
            #endif
        }
    }
}
