import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// The weekly reset on the week page (prototype `resetSection`): a card with its four steps on
/// the reset day, "done · see you Sunday" once finished, and a quiet "Start early" otherwise.
struct WeeklyResetCard: View {
    let today: LocalDay
    /// Opens the reset. The Calendar page owns the sheet, as it does every other one, so the
    /// tap always lands (UX review B1: "Start early" did nothing).
    let start: () -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let p = session.preferences
        let day = p.resetDay ?? .sunday
        let week = today.startOfWeek(session.weekStart)
        let reached = (0...week.days(until: today)).contains { week.adding(days: $0).weekday == day }
        Group {
            if p.resetOn == false {
                EmptyView()
            } else if p.resetDoneWeek == week.iso {
                HStack(spacing: 8) {
                    LineIcon(.check, size: 13)
                    Text("Weekly reset done · see you \(day.fullName)")
                }
                .font(MiraTheme.Fonts.serifItalic(14)).foregroundStyle(MiraTheme.sub)
            } else if !reached || p.resetDismissedWeek == week.iso {
                // A pill where it fits on one line; at the largest sizes, two plain lines in a
                // rounded box instead of a pill three lines tall (UI recheck R5).
                Fits {
                    HStack(spacing: 8) {
                        LineIcon(.loop, size: 13)
                        Text("Weekly reset · \(day.fullName)").lineLimit(1)
                        Button("Start early", action: start).buttonStyle(MiraButtonStyle(kind: .link, small: true)).fixedSize()
                    }
                    .fixedSize()
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(MiraTheme.paper2, in: Capsule())
                } narrow: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            LineIcon(.loop, size: 13)
                            // One line, a little smaller if it must: two lines in all, never three
                            // with a cut (final recheck).
                            Text("Weekly reset · \(day.fullName)").lineLimit(1).minimumScaleFactor(0.45)
                        }
                        Button("Start early", action: start).buttonStyle(MiraButtonStyle(kind: .link, small: true))
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .font(MiraTheme.Fonts.serifItalic(14)).foregroundStyle(MiraTheme.sub)
            } else {
                Card {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Weekly reset").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                        Spacer()
                        Button { dismissForWeek(week) } label: { LineIcon(.close, size: 12).foregroundStyle(MiraTheme.faint) }
                            .buttonStyle(.plain).accessibilityLabel("Dismiss this week's reset")
                    }
                    FlowLayout(spacing: 8, rowSpacing: 8) {
                        ForEach(Array(WeeklyResetSheet.steps.enumerated()), id: \.offset) { i, name in
                            HStack(spacing: 6) {
                                Text("\(i + 1)").font(MiraTheme.Fonts.inter(11).weight(.bold)).foregroundStyle(MiraTheme.accentInk)
                                Text(name).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.ink)
                            }
                            .padding(.horizontal, 10).frame(height: 28)
                            .background(MiraTheme.paper2, in: Capsule())
                        }
                    }
                    HStack {
                        Button("Start the reset", action: start).buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                        Spacer()
                        let n = session.queries.openThisWeek(today: today, weekStart: session.weekStart).count
                        if n > 0 {
                            Text("\(n) still open this week").font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                        }
                    }
                }
            }
        }
    }

    private func dismissForWeek(_ week: LocalDay) {
        let before = session.preferences.resetDismissedWeek
        withAnimation(MiraTheme.Motion.ease) { session.preferences.resetDismissedWeek = week.iso }
        session.show(Undo("Reset dismissed for this week") { [session] in
            session.preferences.resetDismissedWeek = before
        })
    }
}

/// The four steps (prototype `weekly-reset` sheet): look back, move what's open, check focus,
/// plan the week. Every change goes through Commands with its own Undo.
struct WeeklyResetSheet: View {
    static let steps = ["Look back", "Move what’s open", "Check focus", "Plan the week"]
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openPlace) private var openPlace
    @State private var step = 0
    @State private var look = ""

    var body: some View {
        let _ = session.revision
        let week = today.startOfWeek(session.weekStart)
        VStack(alignment: .leading, spacing: 16) {
            SheetHeader("Weekly reset") {
                Text("\(weekLabel(week)) · step \(step + 1) of 4 · \(Self.steps[step])")
                    .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            }
            HStack(spacing: 6) {
                ForEach(Array(Self.steps.enumerated()), id: \.offset) { i, name in
                    Button { withAnimation(MiraTheme.Motion.ease) { step = i } } label: {
                        VStack(spacing: 4) {
                            Capsule().fill(i <= step ? MiraTheme.ink : MiraTheme.line).frame(height: 4)
                            Text(name).font(MiraTheme.Fonts.inter(11)).foregroundStyle(i == step ? MiraTheme.ink : MiraTheme.faint)
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Step \(i + 1): \(name)")
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch step {
                    case 0: lookBack
                    case 1: moveOpen(week)
                    case 2: focus
                    default: planNext(week)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(step)
                .transition(.opacity)
            }
            .frame(maxHeight: 380)
            HStack {
                if step > 0 { Button("Back") { withAnimation(MiraTheme.Motion.ease) { step -= 1 } }.buttonStyle(MiraButtonStyle(kind: .ghost)) }
                Spacer()
                if step < 3 {
                    Button("Skip this step") { withAnimation(MiraTheme.Motion.ease) { step += 1 } }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
                    Button("Next") { withAnimation(MiraTheme.Motion.ease) { step += 1 } }.buttonStyle(MiraButtonStyle(kind: .dark))
                } else {
                    Button("Finish the reset") { finish(week) }.buttonStyle(MiraButtonStyle(kind: .dark))
                }
            }
        }
        .miraSheet(.medium)
    }

    // MARK: Steps

    @ViewBuilder private var lookBack: some View {
        let lb = session.queries.lookBack(today: today, weekStart: session.weekStart)
        HStack(spacing: 12) {
            stat(lb.done, lb.done == 1 ? "thing done" : "things done")
            stat(lb.habitsOnPace, lb.habitsOnPace == 1 ? "habit on pace" : "habits on pace")
            stat(lb.pages, lb.pages == 1 ? "page written" : "pages written")
        }
        if !lb.moods.isEmpty {
            HStack(spacing: 10) {
                ForEach(lb.moods, id: \.day) { m in
                    VStack(spacing: 2) {
                        MoodFace(Mood.named(m.label ?? "") ?? Mood.named("calm")!, size: 32, floats: false)
                        Text(m.day.weekday.short).font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.faint)
                    }
                }
            }
        }
        VStack(alignment: .leading, spacing: 6) {
            Text("What worked, what didn’t?").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.sub)
            PlainField(placeholder: "One line…", text: $look)
            Text("Kept in Notes under Weekly reset when you finish.").font(MiraTheme.Fonts.caption).foregroundStyle(MiraTheme.faint)
        }
    }

    private func stat(_ n: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(n)").font(MiraTheme.Fonts.serif(28)).foregroundStyle(MiraTheme.ink)
            Text(label).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder private func moveOpen(_ week: LocalDay) -> some View {
        let open = session.queries.openThisWeek(today: today, weekStart: session.weekStart)
        let next = week.adding(days: 7)
        if open.isEmpty {
            Text("Nothing left open.").font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(MiraTheme.pencil)
        }
        ForEach(open) { e in
            VStack(alignment: .leading, spacing: 6) {
                EmojiTitle(e.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                HStack(spacing: 6) {
                    Button("Next week") { session.perform { $0.move(e, to: .day(next)) } }
                        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                    Button("Anytime") { session.perform { $0.move(e, to: .anytime) } }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    Button("Let go") { session.perform { Undo("Let go of \(e.title)", revert: $0.delete(e).revert) } }   // deletes it, with Undo (call-out 5)
                        .buttonStyle(MiraButtonStyle(kind: .danger, small: true))
                }
            }
            .padding(.vertical, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
        }
        let inbox = session.queries.waitingCount(today: session.today)
        if inbox > 0 {
            HStack {
                Text("\(inbox) waiting in Inbox").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                Button("Sort the Inbox") { dismiss(); openPlace(.inbox) }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
        }
    }

    @ViewBuilder private var focus: some View {
        let projects = session.queries.projects(status: .active)
        if projects.isEmpty {
            Text("No projects yet.").font(MiraTheme.Fonts.hand(19)).wholeLetters().foregroundStyle(MiraTheme.pencil)
        }
        ForEach(projects) { p in
            let prog = session.queries.progress(of: p)
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    EmojiTitle(p.title).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink)
                    Text("\(prog.done) of \(prog.total)").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                }
                Spacer()
                ChipButton(p.isFocus ? "In focus" : "Not in focus", isOn: p.isFocus) {
                    session.perform { $0.setFocus(p, !p.isFocus) }
                }
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder private func planNext(_ week: LocalDay) -> some View {
        let next = week.adding(days: 7)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 4), spacing: 8) {
            ForEach(0..<7, id: \.self) { i in
                let d = next.adding(days: i)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(d.weekday.short) \(d.day)").font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                    ForEach(session.queries.items(on: d).filter { !$0.isOccurrence }.prefix(2)) { item in
                        EmojiTitle(item.title).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    }
                }
                .padding(8).frame(maxWidth: .infinity, minHeight: 56, alignment: .topLeading)
                .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 10))
            }
        }
        let anytime = session.queries.anytime().filter { !$0.isDone }.prefix(6)
        if !anytime.isEmpty {
            Text("Pick a few from Anytime for next week").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.sub)
            FlowLayout(spacing: 6, rowSpacing: 6) {
                ForEach(Array(anytime)) { a in
                    ChipButton("+ \(a.title)") { session.perform { $0.move(a, to: .day(next)) } }
                }
            }
        }
    }

    // MARK: Finish

    private func finish(_ week: LocalDay) {
        let line = look.trimmingCharacters(in: .whitespacesAndNewlines)
        if !line.isEmpty { _ = try? session.performQuietly { try $0.keepLookBack(line, week: week) } }
        session.preferences.resetDoneWeek = week.iso
        dismiss()
        session.toasts.show(message: "Weekly reset done. Next week is set.")
    }

    private func weekLabel(_ start: LocalDay) -> String {
        let end = start.adding(days: 6)
        let a = "\(Labels.shortMonthName(start.month)) \(start.day)"
        return start.month == end.month ? "\(a) – \(end.day)" : "\(a) – \(Labels.shortMonthName(end.month)) \(end.day)"
    }
}

/// Seven day chips for the weekly reset's day (prototype `cal.rd` and Settings `set.reset`).
/// Picking a day starts that week's reset afresh.
struct ResetDayPicker: View {
    @Environment(MiraSession.self) private var session
    var body: some View {
        let current = session.preferences.resetDay ?? .sunday
        HStack(spacing: 4) {
            ForEach(Weekday.allCases, id: \.self) { d in
                Button {
                    // The day it already is: nothing changes, and a finished reset stays finished.
                    guard d != current else { return }
                    session.preferences.resetDay = d
                    session.preferences.resetDoneWeek = nil
                    session.preferences.resetDismissedWeek = nil
                    session.toasts.show(message: "Weekly reset on \(d.fullName)")
                } label: {
                    Text(d.short).font(MiraTheme.Fonts.inter(12).weight(.semibold))
                        .foregroundStyle(d == current ? MiraTheme.paper : MiraTheme.ink)
                        .frame(minWidth: 30, maxWidth: 44).frame(height: 30)
                        .background(d == current ? MiraTheme.ink : MiraTheme.paper2, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(d.fullName)
                .accessibilityAddTraits(d == current ? .isSelected : [])
            }
        }
    }
}
