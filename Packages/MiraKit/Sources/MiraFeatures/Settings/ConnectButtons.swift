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
            OffInSettings(text: "Calendar is off for Mira. Turn on Full Access in Settings › Mira › Calendars.")
        } else {
            Button("Connect calendars") { Task { await connections?.connectCalendar() } }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
    }
}

/// A line saying a permission is off, and a button to Mira's page in iOS Settings.
struct OffInSettings: View {
    let text: String
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                .fixedSize(horizontal: false, vertical: true)
            #if os(iOS)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            #endif
        }
    }
}
