import WidgetKit
import SwiftUI
import MiraDesign

// Mira's Home Screen, Lock Screen and StandBy widgets (Design/widgets/widget-spec.md).
// Buttons run App Intents, which change the store through the same commands as the app.

@main
struct MiraWidgetBundle: WidgetBundle {
    init() { MiraFonts.register() }
    var body: some Widget {
        TodayWidget()
        TrackerWidget()
        HabitsWidget()
        QuickCaptureWidget()
        NoticedWidget()
        WeekWidget()
        MonthWidget()
        ProjectWidget()
        NotebookWidget()
        InboxWidget()
        JotItDownControl()
    }
}
