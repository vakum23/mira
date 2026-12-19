import SwiftUI
import MiraCore
import MiraDomain
import MiraServices
import MiraDesign

/// Every device calendar, grouped by account, each with its colour and a switch. The same list
/// in the welcome and in Settings › Connections, so both show and change one choice.
struct CalendarSwitchList: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    /// In the welcome a switch is its own feedback: no Undo toast.
    var quiet = false

    var body: some View {
        let _ = session.revision
        let shown = session.queries.shownCalendarIDs()
        let all = connections?.calendar.calendars() ?? []
        let accounts = all.reduce(into: [String]()) { if !$0.contains($1.account) { $0.append($1.account) } }
        VStack(alignment: .leading, spacing: 4) {
            ForEach(accounts, id: \.self) { account in
                if accounts.count > 1, !account.isEmpty {
                    Text(account.uppercased())
                        .font(Font.custom("Inter", size: 11, relativeTo: .caption).weight(.semibold)).tracking(0.8)
                        .foregroundStyle(MiraTheme.faint)
                        .padding(.top, account == accounts.first ? 0 : 10)
                }
                ForEach(all.filter { $0.account == account }) { cal in
                    SwitchRow(title: cal.title, dot: Color(miraHex: cal.colorHex),
                              isOn: Binding(get: { shown.contains(cal.id) }, set: { on in
                        let seen = cal.seen
                        if quiet {
                            session.performQuietly { $0.setShown(on, calendarID: seen.id, title: seen.title, account: seen.account) }
                        } else {
                            session.perform { $0.setShown(on, calendarID: seen.id, title: seen.title, account: seen.account) }
                        }
                    }))
                }
            }
        }
        .multilineTextAlignment(.leading)
    }
}
