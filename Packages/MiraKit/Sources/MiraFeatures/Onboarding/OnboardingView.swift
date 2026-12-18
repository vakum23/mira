import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// First launch: welcome, calendars, Health, nudges, (iPad) Pencil, then a first thing to
/// write down. Every step can be skipped and asked for again later in Settings.
public struct OnboardingView: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var step = 0
    @State private var first = ""
    @State private var reply: String?
    let finish: () -> Void

    public init(finish: @escaping () -> Void) {
        self.finish = finish
    }

    private var steps: [Step] {
        var s: [Step] = [.welcome, .calendar, .health, .nudges]
        if sizeClass == .regular { s.append(.pencil) }
        s.append(.first)
        return s
    }

    enum Step { case welcome, calendar, health, nudges, pencil, first }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Orb(size: 64)
            switch steps[min(step, steps.count - 1)] {
            case .welcome:
                title("Hello, I'm Mira.")
                text("Write freely. Tap Parse, and I'll file each line into tasks, events, habits and notes. No forms.")
                primary("Begin") { next() }
            case .calendar:
                title("Your calendars")
                text("I can show your calendar events beside your plans. I read them where they are and never copy them.")
                primary("Connect calendars") { Task { await connections?.connectCalendar(); next() } }
                secondary("Not now") { next() }
            case .health:
                title("Health")
                text("Steps, sleep and mindful minutes can fill in your trackers and habits on their own.")
                primary("Connect Health") { Task { await connections?.connectHealth(); next() } }
                secondary("Not now") { next() }
            case .nudges:
                title("Nudges")
                text("A few gentle reminders a day, never in quiet hours. You choose which kinds in Settings.")
                primary("Allow nudges") { Task { _ = await connections?.nudges?.scheduler.requestAccess(); next() } }
                secondary("Not now") { next() }
            case .pencil:
                title("Write with Pencil")
                text("The notebook takes Apple Pencil, left or right hand. Your finger scrolls; the Pencil writes.")
                primary("Got it") { next() }
            case .first:
                title("What's on your mind?")
                text("Write one thing, like \"call the vet friday at 10am\".")
                PlainField(placeholder: "One thing", text: $first, submit: add)
                if let reply {
                    Text(reply).font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
                    primary("Go to Today", action: done)
                } else {
                    primary("Add it", action: add)
                    secondary("Skip", action: done)
                }
            }
            Spacer()
            HStack(spacing: 6) {
                ForEach(steps.indices, id: \.self) { i in
                    Capsule().fill(i == step ? MiraTheme.accent : MiraTheme.chip).frame(width: i == step ? 18 : 6, height: 6)
                }
            }
            .accessibilityHidden(true)
        }
        .padding(32)
        .frame(maxWidth: 520, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MiraTheme.paper.ignoresSafeArea())
        .animation(MiraTheme.Motion.spring, value: step)
    }

    private func title(_ s: String) -> some View {
        Text(s).font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
    }

    private func text(_ s: String) -> some View {
        Text(s).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true)
    }

    private func primary(_ label: String, action: @escaping () -> Void) -> some View {
        Button(label, action: action).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
    }

    private func secondary(_ label: String, action: @escaping () -> Void) -> some View {
        Button(label, action: action).buttonStyle(MiraButtonStyle(kind: .ghost))
    }

    private func next() { step += 1 }

    private func add() {
        let engine = AskEngine(queries: session.queries, today: session.today, minute: session.minuteNow())
        guard !first.trimmingCharacters(in: .whitespaces).isEmpty,
              (try? session.perform({ try engine.apply(.add(text: first), with: $0) })) != nil else { return }
        reply = "Got it. It's on your list."
    }

    private func done() {
        session.preferences.finishedOnboarding = true
        finish()
    }
}
