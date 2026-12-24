import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraParse
import MiraServices
import MiraDesign
#if canImport(PencilKit) && os(iOS)
import PencilKit
#endif

/// First launch, drawn from the prototype (`system.js` onboarding): a warm glow that moves per
/// step, the wordmark, progress dashes and "Skip to Today". Welcome with Sign in with Apple →
/// What should I call you? → Bring your calendar? → Apple Health? → (iPad) which hand → Coming from somewhere? → What do
/// you want to get done? (handwritten on iPad) → "I found N things." beside your first planner.
public struct OnboardingView: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @State private var step = 0
    @State private var typed = ""
    @State private var sample = false
    @State private var reading = false
    @State private var unreadable = false
    @State private var found: [(group: WelcomeGroup, title: String)] = []
    @State private var calendarOn = false
    @State private var healthOn = false
    /// Asked and answered "no" (or nothing to read): the step says Continue instead of a
    /// button that would do nothing a second time.
    @State private var calendarAsked = false
    @State private var healthAsked = false
    /// What was read on "Show me", and what it was read from: Back then "Show me" again with
    /// the same words moves on instead of filing everything twice.
    @State private var lastRead: (input: String, undo: Undo)?
    /// What the last read of the sample made, so taking that read back also drops its ids.
    @State private var lastSampleMade: [UUID] = []
    @State private var health: [HealthMetric: Double] = [:]
    /// The name as typed on "What should I call you?", saved on Continue.
    @State private var name = ""
    @FocusState private var nameFocused: Bool
    #if canImport(PencilKit) && os(iOS)
    @State private var canvas = PageCanvasView()
    #endif
    @Environment(\.horizontalSizeClass) private var sizeClass
    let finish: () -> Void

    /// Only "What should I call you?", after Delete everything (Q20). Kept from the start, so the
    /// step doesn't change under her as it closes.
    @State private var nameOnly: Bool

    public init(nameOnly: Bool = false, finish: @escaping () -> Void) {
        _nameOnly = State(initialValue: nameOnly)
        self.finish = finish
    }

    enum Step { case welcome, name, calendar, health, weather, pencil, prompt, answer }

    private var steps: [Step] {
        if nameOnly { return [.name] }
        var s: [Step] = [.welcome, .name, .calendar]
        // No Health step where there is no Health (the Mac): no button that does nothing.
        if connections?.health.isAvailable == true { s.append(.health) }
        if connections?.sky != nil { s.append(.weather) }
        if Device.isPad { s.append(.pencil) }
        // No "Coming from somewhere?" step (astrid, Dec 19): importing lives in Settings › Data.
        return s + [.prompt, .answer]
    }

    private var current: Step { steps[min(step, steps.count - 1)] }
    private var phone: Bool { sizeClass == .compact && !Device.isMac }

    /// Where the warm glow sits for each step.
    private var glow: UnitPoint {
        [UnitPoint(x: 0.18, y: 0.22), .init(x: 0.78, y: 0.18), .init(x: 0.7, y: 0.72), .init(x: 0.24, y: 0.7),
         .init(x: 0.5, y: 0.2), .init(x: 0.82, y: 0.5), .init(x: 0.5, y: 0.6), .init(x: 0.3, y: 0.3)][step % 8]
    }

    public var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(spacing: 14) { stepBody }
                    .multilineTextAlignment(current == .answer ? .leading : .center)
                    .frame(maxWidth: current == .answer ? 980 : 560)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, phone ? 22 : 40)
                    .padding(.vertical, 10)
                    .id(step)
                    .transition(.asymmetric(insertion: .offset(y: 22).combined(with: .opacity), removal: .opacity))
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(.center, for: .alignment)
            footer
        }
        .background {
            ZStack {
                MiraTheme.paper
                RadialGradient(colors: [Color(red: 244 / 255, green: 200 / 255, blue: 130 / 255).opacity(0.55), .clear],
                               center: glow, startRadius: 0, endRadius: 520)
                RadialGradient(colors: [Color(red: 200 / 255, green: 190 / 255, blue: 240 / 255).opacity(0.25), .clear],
                               center: UnitPoint(x: 0.8, y: 0.9), startRadius: 0, endRadius: 460)
            }
            .animation(.easeInOut(duration: 1), value: step)
            .ignoresSafeArea()
        }
        .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.8), value: step)
        .sensoryFeedback(.selection, trigger: step)
        // "Replay the welcome" with everything already connected says so from the start.
        .task {
            calendarOn = connections?.calendar.hasAccess ?? false
            await connections?.refreshHealth()
            // Connected only once Health gave a value: asked isn't yes (UX review N23/W20).
            if connections?.healthConnected == true { health = await healthValues() }
            healthOn = connections?.healthConnected == true && !health.isEmpty
        }
    }

    // MARK: Chrome

    private var topBar: some View {
        HStack(spacing: 14) {
            Group {
                if step > 0 {
                    BackLink("Back") { step -= 1 }
                } else {
                    Text("mira").font(MiraTheme.Fonts.serifItalic(24).weight(.medium))
                        .foregroundStyle(MiraTheme.ink)
                }
            }
            .frame(minWidth: phone ? 0 : 90, alignment: .leading)
            Spacer(minLength: 0)
            // One step on its own has no progress to show.
            HStack(spacing: 6) {
                ForEach(steps.indices, id: \.self) { i in
                    Capsule()
                        .fill(i < step ? MiraTheme.accent2 : i == step ? MiraTheme.accent : MiraTheme.line)
                        .frame(width: i == step ? (phone ? 20 : 40) : (phone ? 9 : 22), height: 4)
                }
            }
            .animation(MiraTheme.Motion.pop, value: step)
            .accessibilityElement()
            .accessibilityLabel("Step \(step + 1) of \(steps.count)")
            .opacity(nameOnly ? 0 : 1)
            .accessibilityHidden(nameOnly)
            Spacer()
            // Left out where it can't be used, so nothing invisible is tappable or read aloud.
            Group {
                if current != .answer && current != .name {
                    Button("Skip to Today", action: skip)
                        .font(MiraTheme.Fonts.inter(phone ? 12 : 13).weight(.medium))
                        .foregroundStyle(MiraTheme.accent)
                        .buttonStyle(.plain)
                        .fixedSize()
                        .frame(minHeight: 44)
                }
            }
            .frame(minWidth: phone ? 0 : 90, alignment: .trailing)
        }
        .padding(.horizontal, phone ? 20 : 32)
        .padding(.top, phone ? 14 : 22)
        .frame(minHeight: 60)
    }

    @ViewBuilder
    private var footer: some View {
        let buttons = Group {
            switch current {
            case .welcome:
                EmptyView()
            case .name:
                primary("Continue", action: nameDone)
                    .disabled(trimmedName.isEmpty)
                    .opacity(trimmedName.isEmpty ? 0.4 : 1)
            // Each optional step can be declined on its own: "Not now" skips only this step and
            // goes on; "Skip to Today" is the way out of the whole welcome (UX review W20).
            case .calendar:
                if calendarOn {
                    let n = shownCalendars
                    primary(n == 0 ? "Not now" : n == 1 ? "Bring 1 calendar" : "Bring \(n) calendars") { next() }
                } else if calendarAsked || connections?.calendar.wasRefused == true {
                    // Asked and not given: declining is all that's left here.
                    primary("Not now") { next() }
                } else {
                    secondary("Not now") { next() }
                    primary("Connect calendars") { Task { await connectCalendar() } }
                }
            case .health:
                if healthOn {
                    primary("Continue") { next() }
                } else if healthAsked {
                    primary("Not now") { next() }
                } else {
                    secondary("Not now") { next() }
                    primary("Allow Health") { Task { await connectHealth() } }
                }
            case .weather:
                if connections?.sky?.canRead == true {
                    primary("Continue") { next() }
                } else if connections?.sky?.wasRefused == true {
                    primary("Not now") { next() }
                } else {
                    secondary("Not now") { next() }
                    primary("Show the weather") {
                        Task {
                            await connections?.connectSky()
                            // A yes moves on; a no stays, saying where to turn it on.
                            if connections?.sky?.canRead == true { next() }
                        }
                    }
                }
            case .pencil:
                primary("Continue") { next() }
            case .prompt:
                primary(reading ? "Reading…" : "Show me", icon: .chevR) { Task { await readPrompt() } }
                    .disabled(reading)
            case .answer:
                primary("Open Today", icon: .chevR, action: done)
            }
        }
        Group {
            if phone {
                VStack(spacing: 10) { buttons }.padding(.horizontal, 22).padding(.bottom, 24)
            } else {
                HStack(spacing: 10) { buttons }.padding(.horizontal, 32).padding(.bottom, 34)
            }
        }
        .frame(minHeight: 76)
    }

    // MARK: Steps

    @ViewBuilder
    private var stepBody: some View {
        switch current {
        case .welcome:
            ZStack {
                Ripples(size: phone ? 92 : 112)
                Orb(size: phone ? 92 : 112)
            }
            .padding(.top, 40)
            .padding(.bottom, 64)
            kicker("Welcome")
            heading("Hello, I’m Mira.")
            lede("One calm place for your plans and pages.")
            AppleSignInButton(width: phone ? nil : 280) {
                Task { try? await Task.sleep(for: .seconds(0.6)); next() }
            }
            .frame(maxWidth: phone ? .infinity : nil)
            if session.preferences.appleUserID != nil {
                primary("Continue") { next() }.padding(.top, 4)
            } else {
                // Sign in can fail on a test device; she can still set up and sign in later in Settings.
                Button("Not now") { next() }.buttonStyle(MiraButtonStyle(kind: .link)).fixedSize()
            }
        case .name:
            if !nameOnly { kicker("First") }
            heading("What should I call you?")
            TextField("Your name", text: $name)
                .font(MiraTheme.Fonts.serifItalic(phone ? 22 : 26))
                .foregroundStyle(MiraTheme.ink)
                .multilineTextAlignment(.center)
                .textContentType(.givenName)
                #if os(iOS)
                .textInputAutocapitalization(.words)
                #endif
                .autocorrectionDisabled()
                .focused($nameFocused)
                .submitLabel(.continue)
                .onSubmit { if !trimmedName.isEmpty { nameDone() } }
                .padding(.horizontal, 18).padding(.vertical, 14)
                .frame(maxWidth: 380)
                .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(nameFocused ? MiraTheme.accent : MiraTheme.line))
                .accessibilityLabel("Your name")
                .padding(.top, 10)
                .onAppear {
                    // Sign in with Apple may have given a first name; she can change it here.
                    if name.isEmpty { name = session.preferences.name ?? "" }
                    nameFocused = name.isEmpty
                }
            lede("You can change it later in Settings.").padding(.top, 4)
        case .calendar:
            let _ = session.revision
            kicker(calendarOn ? "Connected" : "Optional")
            heading("Bring your calendar?")
            if let first = firstName { lede("Nice to meet you, \(first). Pick the calendars you want in Mira.") }
            MiniWeek(on: calendarOn, today: session.today, weekStart: session.preferences.weekStart, events: weekEvents)
                .padding(.top, 6)
            if !calendarOn && connections?.calendar.wasRefused == true {
                ConnectCalendarButton().frame(maxWidth: 380).padding(.top, 6)
            }
            if calendarOn {
                CalendarSwitchList(quiet: true)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .frame(maxWidth: 460)
                    .background(MiraTheme.card.opacity(0.8), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MiraTheme.line))
                    .transition(.opacity)
            }
        case .health:
            // Already on, it says so; there's nothing to decline, so Continue is the one button.
            kicker(healthOn ? "Connected" : "Optional")
            heading("Apple Health?")
            lede(healthOn ? "Steps, sleep and mindful minutes, from Apple Health."
                 : healthAsked ? "Nothing came through from Apple Health. You can turn it on later in Settings › Connections."
                 : "Steps, sleep and mindful minutes.")
            HStack(spacing: 28) {
                HealthRing(label: "Steps", value: healthOn ? health[.steps].map { $0.formatted(.number.precision(.fractionLength(0))) } : nil,
                           color: MiraTheme.Tracker.steps, progress: healthOn ? min(1, (health[.steps] ?? 0) / 15000) : 0, delay: 0)
                HealthRing(label: "Sleep", value: healthOn ? health[.sleepMinutes].map { "\(Int($0) / 60)h \(Int($0) % 60)m" } : nil,
                           color: MiraTheme.Tracker.sleep, progress: healthOn ? Double(SleepReading(minutes: health[.sleepMinutes] ?? 0).score) / 100 : 0, delay: 0.15)
                HealthRing(label: "Mindful", value: healthOn ? health[.mindfulMinutes].map { "\(Int($0)) min" } : nil,
                           color: MiraTheme.Tracker.mindful, progress: healthOn ? min(1, (health[.mindfulMinutes] ?? 0) / 20) : 0, delay: 0.3)
            }
            .padding(.top, 8)
        case .weather:
            kicker(connections?.sky?.canRead == true ? "Connected" : "Optional")
            heading("The weather on Today?")
            lede("Mira uses your rough location for the weather and sunset. It stays on this device.")
            if connections?.sky?.wasRefused == true {
                OffInSettings(text: "Location is off for Mira. Turn it on in Settings › Mira › Location.",
                              mac: "Location is off for Mira. Turn it on in System Settings › Privacy & Security › Location Services.",
                              pane: "Privacy_LocationServices")
                    .frame(maxWidth: 380).padding(.top, 6)
            }
        case .pencil:
            kicker("This iPad")
            heading("Which hand holds the Pencil?")
            HStack(spacing: 18) {
                HandChoice(hand: .left, isOn: session.preferences.handedness == .left) { session.preferences.handedness = .left }
                HandChoice(hand: .right, isOn: session.preferences.handedness == .right) { session.preferences.handedness = .right }
            }
            .padding(.top, 8)
        case .prompt:
            heading("What do you want to get done?")
            prompt.padding(.top, 8)
            if sample {
                // astrid, Dec 19: the sample is an idea of what to write; clear it and write your own.
                Button("Clear and write my own") { clearPrompt() }
                    .buttonStyle(MiraButtonStyle(kind: .link)).fixedSize()
            } else {
                Button(Device.isPad ? "Write a sample for me" : "Use a sample") {
                    withAnimation(MiraTheme.Motion.ease) { sample = true; typed = Self.sample }
                }
                .buttonStyle(MiraButtonStyle(kind: .link)).fixedSize()
            }
            if reading {
                // Reading can take a few seconds on device: say so where she's looking.
                HStack(spacing: 10) {
                    Orb(size: 18)
                    Text("Reading what you wrote…").font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.accentInk)
                }
                .padding(.top, 4)
                .transition(.opacity)
                .accessibilityElement(children: .combine)
            }
            if unreadable {
                PencilNote(Device.isPad ? "I couldn't read that. Try writing a little larger." : "Write a few words and I'll sort them.", size: 18)
            }
        case .answer:
            answer
        }
    }

    // MARK: Prompt

    static let hints = ["today", "this week", "this year", "someday"]
    static let sample = "water the plants today\nbook a dentist visit this week\ncall grandma on sunday\nplan a weekend trip by march\nlearn to bake bread this year\ntry pottery someday"

    @ViewBuilder
    private var prompt: some View {
        #if canImport(PencilKit) && os(iOS)
        if Device.isPad {
            ZStack(alignment: .topLeading) {
                PaperBackground(lineHeight: 52)
                Rectangle().fill(MiraTheme.margin).frame(width: 1.5).padding(.leading, 44)
                if sample {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(typed.split(separator: "\n").enumerated()), id: \.offset) { i, line in
                            Text(line).font(MiraTheme.Fonts.hand(30)).wholeLetters().foregroundStyle(MiraTheme.Settings.handInk)
                                .frame(height: 52, alignment: .bottomLeading)
                                .writeIn(delay: Double(i) * 0.35, duration: 0.9)
                        }
                    }
                    .padding(.leading, 60)
                    .padding(.top, 30)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Self.hints, id: \.self) { h in
                            Text(h).font(MiraTheme.Fonts.hand(26)).wholeLetters().foregroundStyle(MiraTheme.Today.handPlaceholder.opacity(0.6))
                                .frame(height: 52, alignment: .bottomLeading)
                        }
                    }
                    .padding(.leading, 58)
                    .padding(.top, 28)
                    .allowsHitTesting(false)
                    InkCanvas(canvas: canvas, ink: InkState(), drawing: nil, drawingPolicy: .anyInput) { _ in unreadable = false }
                }
            }
            .frame(height: max(300, sample ? CGFloat(typed.split(separator: "\n").count) * 52 + 56 : 0))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .miraCardShadow()
            .accessibilityLabel("Writing space")
        } else {
            typedPrompt
        }
        #else
        typedPrompt
        #endif
    }

    private var typedPrompt: some View {
        TextField(Self.hints.map { $0 + "…" }.joined(separator: "\n"), text: $typed, axis: .vertical)
            .lineLimit((phone ? 5 : 6)...10)
            .font(MiraTheme.Fonts.serif(18))
            .foregroundStyle(MiraTheme.ink)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(MiraTheme.line))
            .miraCardShadow()
    }

    // MARK: Answer

    private var answer: some View {
        let groups = WelcomeGroup.allCases.map { g in (g, found.filter { $0.group == g }.map(\.title)) }.filter { !$0.1.isEmpty }
        let todayFirst = found.first { $0.group == .today }?.title
        let layout = phone ? AnyLayout(VStackLayout(alignment: .leading, spacing: 28)) : AnyLayout(HStackLayout(alignment: .center, spacing: 40))
        return layout {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) { Orb(size: 22); Text("Mira") }
                    .font(MiraTheme.Fonts.inter(13).weight(.semibold))
                    .foregroundStyle(MiraTheme.accentInk)
                Text(found.isEmpty ? "Your planner is ready." : "I found \(found.count) thing\(found.count == 1 ? "" : "s").")
                    .font(MiraTheme.Fonts.serifItalic(phone ? 32 : 46))
                    .foregroundStyle(MiraTheme.ink)
                LazyVGrid(columns: [GridItem(.flexible(), alignment: .topLeading), GridItem(.flexible(), alignment: .topLeading)],
                          alignment: .leading, spacing: 16) {
                    ForEach(Array(groups.enumerated()), id: \.offset) { gi, pair in
                        VStack(alignment: .leading, spacing: 6) {
                            kicker(pair.0.rawValue)
                            ForEach(Array(pair.1.enumerated()), id: \.offset) { i, t in
                                HStack(spacing: 8) {
                                    KindGlyph(.task, size: 10).foregroundStyle(MiraTheme.sub)
                                    Text(t).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                                    if fromSample { SampleTag() }
                                }
                                .rise(delay: 0.35 + Double(gi * 2 + i) * 0.12)
                            }
                        }
                    }
                }
                .padding(.top, 6)
                if fromSample {
                    Button("Use my own words instead") { useOwnWords() }
                        .buttonStyle(MiraButtonStyle(kind: .link)).fixedSize()
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 12) {
                kicker("Your first planner")
                FirstPlanner(today: session.today, items: session.queries.items(on: session.today), firstTask: todayFirst)
                    .rise(delay: 0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Pieces

    private func kicker(_ s: String) -> some View {
        Text(s.uppercased()).font(MiraTheme.Fonts.inter(10.5).weight(.bold))
            .tracking(1.5).foregroundStyle(MiraTheme.faint)
    }

    private func heading(_ s: String) -> some View {
        Text(s).font(MiraTheme.Fonts.serifItalic(phone ? 32 : 46)).foregroundStyle(MiraTheme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func lede(_ s: String) -> some View {
        Text(s).font(MiraTheme.Fonts.inter(phone ? 14.5 : 15.5)).foregroundStyle(MiraTheme.sub)
            .lineSpacing(4).frame(maxWidth: 460).fixedSize(horizontal: false, vertical: true)
    }

    private func primary(_ label: String, icon: MiraIcon? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(label)
                if let icon { LineIcon(icon, size: 15) }
            }
            .font(MiraTheme.Fonts.inter(15).weight(.semibold))
            .foregroundStyle(MiraTheme.onDark)
            .padding(.horizontal, 26)
            .frame(maxWidth: phone ? .infinity : nil, minHeight: 46)
            .background(MiraTheme.dark, in: Capsule())
        }
        .buttonStyle(PressScale())
        .keyboardShortcut(.defaultAction)
    }

    private func secondary(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(MiraTheme.Fonts.inter(15).weight(.semibold))
                .foregroundStyle(MiraTheme.ink)
                .padding(.horizontal, 26)
                .frame(maxWidth: phone ? .infinity : nil, minHeight: 46)
                .overlay(Capsule().strokeBorder(MiraTheme.line))
                .contentShape(Capsule())
        }
        .buttonStyle(PressScale())
    }

    // MARK: Data for the steps

    private var weekEvents: [CalendarEvent] {
        guard calendarOn, let c = connections?.calendar else { return [] }
        let start = MiniWeek.start(of: session.today, weekStart: session.preferences.weekStart)
        return c.events(from: start, through: start.adding(days: 6))
    }

    /// Calendars switched on: the button says how many come into Mira.
    private var shownCalendars: Int {
        session.queries.shownCalendarCount(among: (connections?.calendar.calendars() ?? []).map(\.id))
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var firstName: String? {
        (session.preferences.name ?? "").split(separator: " ").first.map(String.init)
    }

    private func saveName() {
        guard !trimmedName.isEmpty else { return }
        name = trimmedName
        session.preferences.name = name
    }

    /// On to the next step, or straight back to Mira when the name was all there was to ask.
    private func nameDone() {
        saveName()
        guard nameOnly else { next(); return }
        session.preferences.askName = nil
        finish()
    }

    private func connectCalendar() async {
        let had = connections?.calendar.hasAccess ?? false
        await connections?.connectCalendar()
        // A first yes brings nothing yet: every calendar starts off and she picks (astrid, Dec 19).
        if !had, let cals = connections?.calendar.calendars(), !cals.isEmpty {
            session.performQuietly { $0.startCalendarsOff(cals.map { ($0.id, $0.title) }) }
        }
        withAnimation(MiraTheme.Motion.ease) {
            calendarOn = connections?.calendar.hasAccess ?? false
            calendarAsked = true
        }
        // A no stays here, saying where to turn it on (the same rule as Settings).
    }

    private func healthValues() async -> [HealthMetric: Double] {
        var values: [HealthMetric: Double] = [:]
        for m in HealthMetric.allCases {
            if let v = await connections?.health.value(m, on: session.today) { values[m] = v }
        }
        return values
    }

    private func connectHealth() async {
        await connections?.connectHealth()
        health = await healthValues()
        // On only when Health gave a value: HealthKit never says she declined, so asked isn't yes.
        withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.2)) {
            healthOn = connections?.healthConnected == true && !health.isEmpty
            healthAsked = true
        }
    }

    // MARK: Actions

    private func readPrompt() async {
        // Same words as last time (she went Back, then Show me): nothing new to read.
        // The sample, edited, is her own words (architect 10): keyed on the text itself.
        if sample && typed != Self.sample { sample = false }
        var input = typed
        #if canImport(PencilKit) && os(iOS)
        if Device.isPad && !sample { input = "ink \(canvas.drawing.dataRepresentation().hashValue)" }
        #endif
        if let last = lastRead, last.input == input, !found.isEmpty { next(); return }
        // Different words: take back what the first read filed, then read again.
        if let last = lastRead { try? last.undo.revert(); session.changed(); lastRead = nil; dropLastSample() }
        reading = true
        defer { reading = false }
        let today = session.today
        // Nothing to read: say so before making a page (each empty try used to add one).
        #if canImport(PencilKit) && os(iOS)
        if Device.isPad && !sample && canvas.drawing.strokes.isEmpty { unreadable = true; return }
        #endif
        if !(Device.isPad && !sample) && typedLines.isEmpty { unreadable = true; return }
        // Her first page: today's, or a fresh one when today's already holds writing. Every
        // step is kept in one Undo, so going Back and reading new words takes back the page
        // and its words too, not just what was filed (QA, Dec 19: a stray page was left).
        var steps: [Undo] = []
        var freshPage: Page?
        var page = session.commands.page(for: today)
        if !(page.lines ?? []).isEmpty || !(page.typedText ?? "").isEmpty || page.drawing != nil {
            let (fresh, made) = session.commands.newPage(on: today, paper: session.preferences.paper.rawValue)
            page = fresh
            freshPage = fresh
            steps.append(made)
        }
        let before = Set((page.lines ?? []).map(\.id))
        #if canImport(PencilKit) && os(iOS)
        if Device.isPad && !sample {
            // Add to whatever is already on today's page, so nothing written there is lost.
            var drawing = (page.drawing.flatMap { try? PKDrawing(data: $0) }) ?? PKDrawing()
            drawing.append(canvas.drawing)
            steps.append(session.commands.replaceDrawing(drawing.dataRepresentation(), on: page))
        } else {
            steps += appendTyped(to: page)
        }
        #else
        steps += appendTyped(to: page)
        #endif
        let (summary, parsed) = await PageParser.parse(page, day: today, session: session)
        session.changed()
        session.show(parsed)
        lastRead = (input, Undo.combined(parsed.message, steps + [parsed]))
        // Exactly what the sample's read made (and a fresh page it started), added to any kept
        // before; never a diff of the store, so nothing synced in meanwhile is taken (architect 2).
        if sample {
            lastSampleMade = Commands.sampleMade(by: summary, freshPage: freshPage)
            session.preferences.sampleIDs = Commands.addingSample(lastSampleMade, to: session.preferences.sampleIDs)
        }
        session.preferences.sampleCardClosed = nil
        let lines = (page.lines ?? []).filter { !before.contains($0.id) }.sorted { $0.order < $1.order }
        guard !lines.isEmpty else { unreadable = true; return }
        // Sorted by where each was really filed, with its date when it's later on, so the list
        // says what the page and Today show (UX review W21).
        found = lines.map { line in
            let e = line.entry
            let source = line.text.replacingOccurrences(of: "✎ ", with: "")
            // Grouped by what the shared date reader read in her words: "…this week" is This
            // week, though it's filed from today (UX review N23).
            let group = WelcomeGroup.of(e?.day, today: today, span: RuleParser.span(in: source, today: today))
            let title = Self.strip(e?.title ?? source)
            return (group, group == .later ? e?.day.map { "\(title) · \(Labels.monthDay($0))" } ?? title : title)
        }
        next()
    }

    /// Typed lines (or the sample) go onto today's page, in her hand on iPad.
    private var typedLines: [String] {
        typed.split(whereSeparator: { $0 == "\n" || $0 == ";" })
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private func appendTyped(to page: Page) -> [Undo] {
        typedLines.prefix(10).map { session.commands.appendLine(Device.isPad ? "✎ " + $0 : $0, to: page) }
    }

    /// The sorting words come off the title, since the group already says them.
    static func strip(_ title: String) -> String {
        var t = title.replacingOccurrences(of: "\\b(today|tonight|this week|this wk|this year|someday|by march|in january)\\b",
                                           with: "", options: [.regularExpression, .caseInsensitive])
        t = t.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        // A date Mira took off can leave its little word behind: "trip in".
        t = t.replacingOccurrences(of: "\\s+(in|by|on|at|for)$", with: "", options: [.regularExpression, .caseInsensitive])
        return t.isEmpty ? title : t
    }

    private func next() { if step < steps.count - 1 { step += 1 } }

    /// "Skip to Today" still asks your name first: Mira greets you by it everywhere.
    private func skip() {
        if (session.preferences.name ?? "").trimmingCharacters(in: .whitespaces).isEmpty, let i = steps.firstIndex(of: .name) {
            step = i
        } else {
            done()
        }
    }

    /// "Here's what I found" came from the sample, not her words.
    private var fromSample: Bool { lastRead?.input == Self.sample }

    /// The last sample read was taken back: its ids go too; any earlier sample's stay.
    private func dropLastSample() {
        guard !lastSampleMade.isEmpty else { return }
        let gone = Set(lastSampleMade)
        let left = (session.preferences.sampleIDs ?? []).filter { !gone.contains($0) }
        session.preferences.sampleIDs = left.isEmpty ? nil : left
        lastSampleMade = []
    }

    /// Back to the blank page or field, with its faint hints.
    private func clearPrompt() {
        withAnimation(MiraTheme.Motion.ease) {
            sample = false
            typed = ""
            unreadable = false
        }
        #if canImport(PencilKit) && os(iOS)
        canvas.drawing = PKDrawing()
        #endif
    }

    /// Takes back everything the sample filed (and its page), then the blank prompt again.
    private func useOwnWords() {
        if let last = lastRead { try? last.undo.revert(); session.changed() }
        lastRead = nil
        found = []
        dropLastSample()
        clearPrompt()
        if let i = steps.firstIndex(of: .prompt) { step = i }
    }

    private func done() {
        // No notifications question here: Today asks once there's something to nudge about, and
        // says why (build 14, 5.11).
        session.preferences.finishedOnboarding = true
        session.preferences.askName = nil
        finish()
        // "Open Today" and "Skip to Today" land on Today, also on iPad, which otherwise opens on
        // the notebook (UX review B4).
        Place.open(.today)
        let first = session.preferences.name?.split(separator: " ").first.map(String.init)
        session.toasts.show(message: first.map { "Welcome, \($0)" } ?? "Welcome to Mira")
    }
}

// MARK: - Step art

/// Three rings rippling out from the welcome orb.
private struct Ripples: View {
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(paused: reduceMotion || MiraTheme.Motion.still)) { t in
            let s = t.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    let p = ((s + Double(i) * 1.2).truncatingRemainder(dividingBy: 3.6)) / 3.6
                    Circle().strokeBorder(Color(red: 232 / 255, green: 170 / 255, blue: 80 / 255).opacity(0.5 * (1 - p)), lineWidth: 1.5)
                        .frame(width: size * (1 + p * 0.5), height: size * (1 + p * 0.5))
                }
            }
        }
        .frame(width: size * 1.5, height: size * 1.5)
        .accessibilityHidden(true)
    }
}

/// The week that fills with events once the calendar is connected.
private struct MiniWeek: View {
    /// The first day of today's week, as her week starts (as every other week in the app).
    static func start(of today: LocalDay, weekStart: Weekday) -> LocalDay {
        today.adding(days: -((today.weekday.rawValue - weekStart.rawValue + 7) % 7))
    }

    let on: Bool
    let today: LocalDay
    var weekStart: Weekday = .monday
    let events: [CalendarEvent]

    var body: some View {
        let start = MiniWeek.start(of: today, weekStart: weekStart)
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { i in
                let day = start.adding(days: i)
                let isToday = day == today
                VStack(spacing: 4) {
                    Text(["M", "T", "W", "T", "F", "S", "S"][day.weekday.rawValue])
                        .font(MiraTheme.Fonts.inter(10).weight(.bold)).foregroundStyle(MiraTheme.faint)
                    Text("\(day.day)").font(MiraTheme.Fonts.serif(20)).foregroundStyle(isToday ? MiraTheme.accent : MiraTheme.ink)
                    ForEach(Array(events.filter { $0.day == day }.prefix(3).enumerated()), id: \.offset) { k, e in
                        EmojiTitle(e.title)
                            .font(MiraTheme.Fonts.inter(9.5).weight(.medium))
                            .foregroundStyle(MiraTheme.accentInk)
                            .lineLimit(2)
                            .minimumScaleFactor(0.75)
                            .padding(.horizontal, 3).padding(.vertical, 3)
                            .frame(maxWidth: .infinity)
                            .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 6))
                            .opacity(on ? 1 : 0)
                            .offset(y: on ? 0 : -10)
                            .animation(MiraTheme.Motion.pop.delay(0.1 + Double(i) * 0.07 + Double(k) * 0.1), value: on)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 124)
                .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay { if isToday { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(MiraTheme.accent, lineWidth: 1.5) } }
                .miraCardShadow()
            }
        }
    }
}

private struct HealthRing: View {
    let label: String
    let value: String?
    let color: Color
    let progress: Double
    let delay: Double
    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(color.opacity(0.18), lineWidth: 7)
                Circle().trim(from: 0, to: progress)
                    .stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.2).delay(delay), value: progress)
            }
            .frame(width: 60, height: 60)
            .padding(7)
            Text(value ?? "—").font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink)
            Text(label).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct HandChoice: View {
    let hand: Preferences.Handedness
    let isOn: Bool
    let action: () -> Void
    @State private var drawn: CGFloat = 0

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                ZStack(alignment: hand == .right ? .topLeading : .topTrailing) {
                    PaperBackground(lineHeight: 24)
                    VStack(spacing: 5) {
                        ForEach(["#2E3A5A", "#D18A26", "#C2577A"], id: \.self) { Circle().fill(Color(miraHex: $0)).frame(width: 12, height: 12) }
                    }
                    .padding(6)
                    .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 12))
                    .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.4), radius: 6, y: 4)
                    .padding(10)
                    Scribble().trim(from: 0, to: drawn)
                        .stroke(MiraTheme.Settings.handInk, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 120, height: 30)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .offset(y: 15)
                }
                .frame(width: 220, height: 150)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay { if isOn { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(MiraTheme.accent, lineWidth: 2.5) } }
                .miraCardShadow()
                Text(hand == .left ? "Left hand" : "Right hand")
                    .font(MiraTheme.Fonts.serifItalic(17))
                    .foregroundStyle(isOn ? MiraTheme.ink : MiraTheme.sub)
            }
        }
        .buttonStyle(PressScale())
        .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
        .onChange(of: isOn, initial: true) { _, on in
            drawn = 0
            if on { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.4).delay(0.2)) { drawn = 1 } }
        }
    }
}

private struct Scribble: Shape {
    func path(in r: CGRect) -> Path {
        let s = r.width / 120
        var p = Path()
        p.move(to: CGPoint(x: 4 * s, y: 20 * s))
        let pts: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (14, 6, 22, 6, 24, 18), (26, 30, 34, 26, 40, 14), (46, 2, 50, 4, 56, 18),
            (62, 32, 70, 24, 76, 12), (82, 0, 90, 8, 96, 20)]
        for q in pts {
            p.addCurve(to: CGPoint(x: q.4 * s, y: q.5 * s), control1: CGPoint(x: q.0 * s, y: q.1 * s), control2: CGPoint(x: q.2 * s, y: q.3 * s))
        }
        p.addLine(to: CGPoint(x: 112 * s, y: 14 * s))
        return p
    }
}

/// "Your first planner": today's page with its times, a now line and the first thing she wrote.
private struct FirstPlanner: View {
    let today: LocalDay
    let items: [DayItem]
    let firstTask: String?

    var body: some View {
        let timed = items.filter { $0.startMinute != nil }.sorted { ($0.startMinute ?? 0) < ($1.startMinute ?? 0) }.prefix(4)
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(today.date().formatted(.dateTime.weekday(.wide))).font(MiraTheme.Fonts.serifItalic(24)).foregroundStyle(MiraTheme.ink)
                Text(today.date().formatted(.dateTime.month(.abbreviated).day())).font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
            }
            .padding(.leading, -54)
            .padding(.bottom, 8)
            ForEach(Array(timed.enumerated()), id: \.offset) { i, item in
                HStack(spacing: 10) {
                    Text(Labels.time(minute: item.startMinute ?? 0).replacingOccurrences(of: " AM", with: "").replacingOccurrences(of: " PM", with: ""))
                        .font(MiraTheme.Fonts.inter(11).weight(.medium))
                        .foregroundStyle(MiraTheme.faint)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(width: 44, alignment: .leading)
                        .padding(.leading, -56)
                    EmojiTitle(item.title).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                }
                .frame(height: 34)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { Rectangle().fill(MiraTheme.rule).frame(height: 1) }
                .rise(delay: 1 + Double(i) * 0.12)
            }
            if timed.isEmpty {
                PencilNote("Nothing timed yet. Your day starts here.", size: 18).frame(height: 34)
            }
            if let firstTask {
                HStack(spacing: 8) {
                    KindGlyph(.task, size: 10).foregroundStyle(MiraTheme.sub)
                    Text(firstTask).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 10))
                .padding(.top, 10)
                .pop(on: true)
            }
        }
        .padding(EdgeInsets(top: 16, leading: 72, bottom: 18, trailing: 18))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .leading) {
            Rectangle().fill(MiraTheme.margin).frame(width: 1.5).padding(.leading, 60)
        }
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.25), radius: 20, y: 14)
    }
}

/// A small "sample" mark beside what the welcome's sample made.
struct SampleTag: View {
    var body: some View {
        Text("sample")
            .font(MiraTheme.Fonts.inter(10.5).weight(.semibold))
            .foregroundStyle(MiraTheme.sub)
            .padding(.horizontal, 6).padding(.vertical, 1.5)
            .overlay(Capsule().strokeBorder(MiraTheme.line))
    }
}
