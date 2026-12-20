# Widgets: designer + UI review

Scope: App/MiraWidgets/*, App/MiraWidgetSnapshots, App/Shared (intents, store). Checked against
Design/widgets/widget-spec.md (the same as /mnt/project-files/widgets/widget-spec.md), Design/compare/widgets,
and the prototype's js/widgets.js and css/widgets.css. The prototype's widget lineup is older than the
approved spec: it has Listening/Up next/List and no Week/Month/Noticed. Where the two differ, the approved
spec wins for the lineup and layout, and the prototype is used only for the shared look (Lock Screen
typography, deep-link behaviour). The Watch app shares no widget code, so it is out of scope.

1. [High] Apple Health and calendar trackers show nothing in widgets, while the app shows the reading
   Where: App/MiraWidgets/WidgetReader.swift:57 (`let value = t.total(on: today)`), :108-111; TrackerWidget.swift:132 (a value of 0 gives "") 
   vs Packages/MiraKit/Sources/MiraFeatures/Today/TrackersGrid.swift:9-11, 85-97 (app reads Health live, "Nothing from Health is stored"; calendar counts come from `cal.count`)
   Now: The widget reads only stored logs, so Steps, Sleep, Mindful from Health, and calendar-fed trackers always show an empty ring with no value ("" / "—") on Home, tiles, the week strip and Lock circular. Today's Steps tile shows 9,240.
   Should: Show the same value as Today's tile. Spec: "Apple Health (amber ring, value, 'of 15,000 · Apple Health')". Done means: "the change shows in the app" and widgets show real data. The app needs to pass today's Health and calendar readings to the widget (a shared snapshot written by the app, or the extension reading HealthKit itself).
   Tag: FIX
   Done: ✓ 20b0c49

2. [High] Running-total and goal trackers show today's amount in the widget but the running total in the app
   Where: WidgetReader.swift:57 and the default `.number` branch :125-133, vs MiraFeatures/Today/TrackerTiles.swift:141-144 (`(c.start ?? 0) + runningTotal(of:through:)`)
   Now: A "total" or "goal" counter (e.g. "saved 240 of 1,000") shows only what was added today in the widget. The bar and "of 1,000" are wrong, and the +1 button looks as if it reset the count.
   Should: Show the same number as Today's tile, from the same query. Brief: "Flag where widgets show a number differently from the app"; CLAUDE.md: derived numbers come from a query.
   Tag: FIX
   Done: ✓ 20b0c49

3. [High] The Mira noticed widget has no answer buttons and no reason line, and shows a pill that is not a button
   Where: App/MiraWidgets/GlanceWidgets.swift:37-46 (`Kicker("Mira noticed")`, `Pill("Open Today")`), :14 (widgetURL today); WidgetReader.swift:278-280 (`kind` is read but never shown)
   Now: It shows the "Mira noticed" kicker, the observation, and a decorative "Open Today" pill (the whole widget opens Today). There is no pencil reason line and no answers. The noticing's kind ("Habit streaks") is never shown.
   Should: Spec item 5: "Kind label, one observation in Fraunces, a pencil reason line, two answer buttons from the noticing (e.g. 'Pick a date' opens the app's date picker; 'Move to anytime' runs the command)". The run-a-command answer should be an App Intent through Commands with an Undo. The open-the-app answer should be a Link to that sheet. Rule: "No button does nothing". The pill looks like a button but is not one.
   Tag: FIX
   Not done: the kind label now shows and the pill is a real link to Today (20b0c49); answer buttons need answers on a noticing, which the domain doesn't have yet (Noticer gives text and kind only), so this needs the answer design first.

4. [High] Deep links drop their target: "Finished", the project and the empty states all open the wrong place
   Where: TrackerWidget.swift:311 and :320 (`mira://tracker/<id>`); Packages/MiraKit/Sources/MiraFeatures/Root/MiraLink.swift:18-19 (`tracker` → Today, `project` → Vision, id ignored); GlanceWidgets.swift:251 (`W.link("vision")`, no project id); TrackerWidget.swift:65 (every tracker widget opens Today); HabitsCaptureWidgets.swift:44 + :126 (the "tap to start one" empty state opens Today)
   Now: Tapping "Finished" or "Finished?" only opens Today, so "Mark as finished?" is never asked. Tapping the Project widget opens Vision, not that project. A tap on a tracker widget, or on a single tile, opens Today rather than that tracker. The Habits empty state says "tap to start one" but opens Today, which has no way to add a habit.
   Should: Spec item 2: "Finished (asks in app 'Mark as finished?')". The prototype opens the item (`wg.open` to `/vision/project` with the id, and `/library/collection` with the id for covers, widgets.js). Spec: each empty state "opens the place to set it up" (Habits → Vision's habits). MiraLink should carry the id and open the tracker's sheet or finish prompt, and the project page.
   Tag: FIX
   Done: ✓ 20b0c49

5. [Medium] Habit checks in the widget behave differently from the app's
   Where: App/Shared/MiraIntents.swift:123 (`if (h.valuesByDay[today] ?? 0) == 0 { log }`); TodayWidget.swift:318-333 (HabitLine); WidgetReader.swift:39-49, vs Commands.swift:403-411 (tapping a done check-habit again unchecks it) and MiraFeatures/Today/TodayCards.swift:660-668 (amount habits show "3 of 8")
   Now: For a done habit, the check is still a button, but a tap does nothing. In the app the same tap unchecks it. For an amount habit (e.g. 8 glasses), the first tap logs 1 and every later tap does nothing. The row never shows "3 of 8", so the user cannot tell why.
   Should: The widget should behave like Today's habit card: toggle check habits, add a step to amount habits, and show the same sub-line ("3 of 8", "1 of 3 this week", "12 days"). Rule: "No button does nothing".
   Tag: FIX
   Done: ✓ 20b0c49

6. [Medium] Countdown words are wrong for past dates and differ from the app
   Where: WidgetReader.swift:100-103; TrackerWidget.swift:616 (Lock circular), :145 (inline); vs MiraCore/DayCount.swift:17-20 and TrackerTiles.swift:127-136
   Now: A date that has passed shows "3 / days until New Year's Day" (DayCount gives big = "3", and the widget hard-codes "days until"). A missing date shows "— days until". The Lock circular shows "1 / days" (no singular). The app's tile says "days to go", "3 days since Jan 1" and "Today / Jan 1".
   Should: Use DayCount's `line` (or its past and today forms) so the words match Today's tile and are correct past the date, and say "day" for 1. Spec copy is "days until". If astrid wants "until" on widgets, change DayCount for both, so the app and the widget say the same thing.
   Tag: FIX
   Done: ✓ 20b0c49

7. [Medium] A book's or show's progress line is worded differently on the widget and in the app
   Where: WidgetReader.swift:160-180 (`thing`), vs MiraFeatures/Today/TrackerFlow.swift:1117-1140 (`thingProgress`, "Shared by Today's tile and the collection's Now strip")
   Now:
   - Widget: "page 142 of 320", "episode 3 of 10", "chapter 4 of 20", "watched ✓", and "5 days so far" (all-time days).
   - App: "p. 142 of 320 · about 5h left", "ep. 3 of 10", "ch. 4 of 20", "Watched ✓ · today", and "2 sessions this week" or "2 days this week".
   The film/game count is a different number (all-time vs this week).
   Should: One shared progress line for the tile, the Now strip and the widget. The spec text "page 142 of 320" disagrees with the app's "p. 142 of 320", so astrid should pick one. Either way, the counts must match (fix "so far" to the week count).
   Tag: ASK-ASTRID (wording); the count mismatch is FIX
   Held for astrid (wording). The count mismatch is fixed: Done: ✓ 20b0c49 (this week's days, not all-time).

8. [Medium] Lock Screen widgets use the system font instead of Mira's
   Where: TodayWidget.swift:267, 271, 274; TrackerWidget.swift:117, 615-623 (`.system(... design: .rounded)`), 651; HabitsCaptureWidgets.swift:77; GlanceWidgets.swift:31, 342
   Now: Headers use `.headline` (SF Pro) and circular numbers use SF Rounded.
   Should: The prototype's Lock Screen uses Inter: `.lk-r-k` is 600 10.5px caps tracked (the same as `Kicker`), and `.lk-r-t` and `.lk-n` are Inter 600 (css/widgets.css:171, 179-180). Spec: "MiraTheme colours and fonts only". Rule: Views use MiraTheme fonts only.
   Tag: FIX
   Done: ✓ 20b0c49

9. [Medium] Tinted and accented rendering is not handled
   Where: The code has no `widgetRenderingMode` or `widgetAccentedRenderingMode` anywhere in App/MiraWidgets. Kit.swift:186-199 (Cover); TrackerWidget.swift:181, 271, 411, 571 and GlanceWidgets.swift:204 (MoodFace); TrackerWidget.swift:400, 709 (tinted tile fills)
   Now: On a tinted Home Screen (iOS 18), the covers and the mood orbs render as flat single-colour silhouettes. The soft tile fills and the amber Pill backgrounds become solid tint blocks. StandBy night mode gets the same full-colour drawing. The snapshot tests draw only light and dark (WidgetSnapshotTests.swift:95-110), so this is untested.
   Should: Spec: "Lock Screen and StandBy use `.widgetRenderingMode` (accented/vibrant): no fills; text plus simple stroke drawings". Done means: "renders in light, dark, tinted and Lock Screen modes". Covers and orbs need `.widgetAccentedRenderingMode(.desaturated/.fullColor)` or the stroke face (`MoodStroke`). Fills should drop in accented mode. Add a tinted column to the snapshots.
   Tag: FIX
   Done: ✓ 20b0c49 (no fills, desaturated covers and stroke faces when tinted or accented). Not done: the tinted snapshot column, because the snapshot tests need a simulator and the Mac was paused for memory.

10. [Medium] Nothing is redacted on the Lock Screen
   Where: The code has no `privacySensitive` or redaction anywhere. TodayWidget.swift:264-293 (event titles, pencil notes); GlanceWidgets.swift:29-35 (Mira noticed observation); TrackerWidget.swift:659-661 (today's mood); HabitsCaptureWidgets.swift:81 (habit names)
   Now: Event titles, Mira's observations about the user and the logged mood all show on a locked phone, even when the user has turned off Lock Screen widget data while locked.
   Should: Mark personal text `.privacySensitive()`, so iOS redacts it when the device is locked and the setting asks for that. Counts and times can stay. The brief's lens includes Lock Screen privacy redaction.
   Tag: FIX
   Done: ✓ 20b0c49

11. [Medium] "Scan page" opens the same thing as "Snap"
   Where: HabitsCaptureWidgets.swift:140, 193 (`mira://capture/scan`); MiraLink.swift:15 (`"snap", "scan"` → `.photo`)
   Now: There are four buttons, but Snap and Scan page both open the same photo capture. The app has no page-scan mode (there is no document camera anywhere in the package).
   Should: Spec item 4: "Write / Speak / Snap / Scan page, each deep-linking to that capture mode". Either build the scan mode (a new flow), or replace the fourth button. Rule: "No button does nothing different from another".
   Tag: ASK-ASTRID
   Held for astrid

12. [Medium] There is no not-connected state: widgets that cannot reach the store say the user has nothing
   Where: App/Shared/SharedStore.swift:286-295 (an extension falls back to a local store, then to `StoreOptions.preview`, which is in-memory and empty); every empty state (TrackerWidget.swift:122, HabitsCaptureWidgets.swift:125, GlanceWidgets.swift:276, TodayWidget.swift:126)
   Now: If the App Group or store will not open, the widgets show "Nothing to track yet.", "No habits due today.", "No projects yet." and "A clear day.". For a user with data, these are false.
   Should: Each widget should have a distinct state in Mira's voice, such as "Open Mira to finish setting up", that opens the app. The brief's lens covers empty, no-data and not-connected states. Design/audit/behaviours.md lists the states every place must handle.
   Tag: FIX
   Done: ✓ 20b0c49

13. [Low] Empty and zero copy differs between sizes of the same widget, and one shows a zero
   Where: TodayWidget.swift:124-127 (small: "nothing on the calendar" / "tap to plan something"), :348-349 (large/XL: "Nothing on the calendar today." / "tap to plan your day"), :176-177 (medium: "No tasks today." / "enjoy the space"), :241 (XL: "no tasks today"), :289 (inline: "Thu 17 · 0 left"); TrackerWidget.swift:117-122 ("Nothing to track yet." / "Add one in Mira" / "Add a tracker in Mira"); GlanceWidgets.swift:32 vs 49 ("Nothing stands out today" with and without a full stop)
   Now: One widget says the same empty thing three ways. With no tasks, the inline widget shows "0 left".
   Should: Use one line per widget, shared by every size. Show nothing (just the day) instead of "0 left". Copy rule: "show nothing for an empty field".
   Tag: FIX
   Done: ✓ 20b0c49

14. [Low] The Today large and XL widgets have no weather
   Where: TodayWidget.swift:198-202 (`dateTitle` only); WidgetReader.todaySnap has no sky data. The app shows it at MiraFeatures/Today/TodayView.swift:272 ("weather icon, 57°, Clear and bright").
   Should: Spec item 1: Large is '"Thursday, Dec 17" + weather'. Use the same sky reading as Today's chip (or leave it out entirely when it is unavailable).
   Tag: FIX
   Done: ✓ 20b0c49

15. [Low] Text is cut off, Month "Coming up" is out of order, and the reference shots are stale
   Where:
   - Cut off: TrackerWidget.swift:375 (cover tile line). Design/compare/widgets/tracker-medium-tiles.png shows "page 142 o…" or "page 1…" at every size.
   - Coming up: WidgetReader.swift:236-247. Events are collected first, countdowns are appended after them, and then `prefix(3)` is taken.
   - Reference shots: Design/compare/widgets/today-xl.png and others still show "bible study", "petco: cat food" and "wedding guest dress", while Sample.swift:20-35 now draws "yoga" and "bake bread".
   Now:
   - The tile's progress line is truncated.
   - A countdown that is due sooner than the 3 events is dropped, or listed out of date order.
   - The compare images no longer match the code, and they carry the old life-like sample content.
   Should:
   - Spec: "nothing cut off" at default and largest text. Use the short form (e.g. "142 of 320") on tiles.
   - Spec: "3 next dated things". Merge, sort by date, then take 3.
   - Regenerate the snapshots. Rule: no personal data in sample content.
   Tag: FIX
   Done: ✓ 20b0c49 (short tile line, Coming up merged and sorted). Not done: regenerating the compare shots, which needs a simulator (the Mac was paused for memory).
# Widgets and App Intents: software architect review

Scope: App/MiraWidgets/*, App/Shared/{SharedStore,MiraIntents}.swift, App/MiraWidgetSnapshots, project.yml and entitlements.
Not repeated here, already reported: the countdown "N days until" bug (today-architect 3), widgets not showing calendar events (calendar-architect 8), widgets not reading settings (settings-architect 1), full-size photos in widgets (library-architect 3), focus project choice (vision-architect), `MarkDoneIntent` toggling a repeating entry back (ask-search-architect 1), and Siri Add skipping the timeline reload (ask-search-architect 8).

1. [High] The widget extension runs CloudKit sync on the shared store, and it can also run the schema migration
   Where: App/Shared/SharedStore.swift:23-31 (the extension calls `makeContainer(options)` with `cloudKitContainer` set); Packages/MiraKit/Sources/MiraModel/Schema.swift:151-169 (`.private(container)` plus `MiraMigrationPlan`, whose custom stages run code: :101-125); App/MiraWidgets/MiraWidgets.entitlements:5-12 (CloudKit, no aps-environment); Schema.swift:187-199 (`openOrRecover` treats every open failure as an unreadable store)
   Now: Two processes, the app and the widget extension, each attach a CloudKit mirror to the same SQLite file. The extension has a small memory budget, lives only for a few seconds and gets no pushes. After an app update, whichever process opens the store first runs the V4→V5 custom stage (`ProjectUpgrade.fill`). That can be the extension, when it reloads a timeline before the app is launched. While that happens, the app's `openOrRecover` makes two attempts. If both fail, it moves the store aside as "unreadable" and opens a fresh one, without checking why the opens failed.
   Should: The app should be the only process that syncs and migrates. The extension and intents open the same file with `cloudKitDatabase: .none`. If the store's version isn't current, they don't migrate it: they show the placeholder state and leave the migration to the app. `openOrRecover` should move a store aside only for a corrupt-file error, not for a busy or locked store. Sources: SharedStore's own doc comment ("a widget or intent never moves the file out from under the app"), README ("Schema changes need a new VersionedSchema and a migration stage", which assumes one process migrates).
   Tag: FIX
   Done: ✓ 20b0c49

2. [High] Widget taps and Siri can write to a store that's thrown away, and still say "Logged"
   Where: App/Shared/SharedStore.swift:30 (the extension's last fallback is `StoreOptions.preview`, which is in memory), :7-8 (the comment says "without [an App Group] widgets show nothing"); Schema.swift:166-167 (with no App Group, the store goes to the default URL, which for the extension is the extension's own sandbox); MiraDomain/Commands.swift:33-35 (`save()` is `try? context.save()`); App/Shared/MiraIntents.swift:24, :125 (always "Added." / "Logged \(h.title).")
   Now: In a build without `MIRA_APP_GROUP`, which is the default Config/Mira.xcconfig, widgets don't "show nothing". They open a second, empty, on-disk store inside the extension's container, so every widget shows its empty state. A tap on a widget button writes into that private store, and the app never sees the change. If the store can't open, the extension writes into memory instead. Save errors are swallowed in every case, and the intent tells the user the action worked.
   Should: In an extension, a store that isn't the shared App Group file must be read-only. Intents should return a "Open Mira to finish setting up" dialog, or throw, instead of writing, and the widgets should show one "Open Mira" state. `Commands` should report a failed save so an intent can say so. Fix the doc comment to match. Source: the rule "No button does nothing" (here a button does something invisible and claims success), and SharedStore's comment.
   Tag: FIX
   Done: ✓ 20b0c49

3. [High] Writes made outside the app don't reach the app, and synced changes don't reach the widgets
   Where: App/Mira/MiraApp.swift:111-117 and :150-153 (timelines reload and nudges replan only when `session.revision` changes or the scene becomes active); MiraDesign/MiraSession.swift:134 (`changed()` is the only thing that bumps `revision`); App/Shared/SharedStore.swift:23, :34-37 (one long-lived `mainContext` per process); there is no observer of `NSPersistentStoreRemoteChange` or persistent history anywhere in App/ or Packages/
   Now: (a) If she logs "Spanish" from the widget while the app is in the background, the nudge planner never runs. The "time for Spanish" reminder still fires, because only the app's `replan()` cancels it, and intents don't call it. (b) When she comes back to the app, it calls `replan()` but not `session.changed()`. The screens that refetch on `session.revision` (CalendarView.swift:60, VisionView.swift:38, MasterListsView.swift:15, …) keep showing the state from before the widget tap until some other change happens in the app. (c) A CloudKit import in the app, for example a change from the Mac, doesn't bump `revision`. The widgets catch up only at their next 15/30-minute refresh.
   Should: Have one "store changed" path. The app observes remote store changes (another process or a CloudKit import), refreshes its context and calls `session.changed()`, which already replans nudges and reloads timelines. Each intent ends with the same shared after-write step: reload timelines and ask the app to replan. Today each intent repeats `WidgetCenter.shared.reloadAllTimelines()` by hand (MiraIntents.swift:78, :124, :179, :210), and AddItemIntent leaves it out. Source: Today, the widgets, Calendar and Vision must agree; the rule "never cache a derived number on a screen". A context that is never refreshed acts as a cache.
   Tag: FIX
   Done: ✓ 20b0c49

4. [High] Widget buttons for habits and tasks follow their own rules, which differ from Today's
   Where: App/Shared/MiraIntents.swift:120-123 (`LogHabitIntent` logs any habit found by id, and only if it has no value yet today), :75-76 (`MarkDoneIntent` acts only when `!e.isDone`); compare Today/TodayCards.swift:626-628 (a tap does nothing for amount or Health habits, and `Commands.log` unchecks a habit that's already done: Commands.swift:404-412); HabitQuery.suggestedEntities filters `source == .manual` (MiraIntents.swift:100), but `perform` doesn't; widget rows: HabitsCaptureWidgets.swift:107, TodayWidget.swift:302, :322
   Now: On the widget, a "Drink 8 glasses" amount habit logs 1 the first time it's tapped and then never again. A Health-sourced habit gets a manual `HabitLog`, which Today never writes. A done habit or task shows a tick, but tapping it does nothing, while the same tap on Today unchecks it. The "already logged" rule lives in the intent (`valuesByDay[today] == 0`) instead of in Commands.
   Should: Put one domain rule, for example `Commands.tap(habit:on:)` plus a `Queries.isTappable(habit)`, behind Today, the widget and Siri. `HabitsSnap.Row` should say whether a row has a button, so amount and Health rows draw no button. The intents should call the same toggle as Today. Source: CLAUDE.md ("All data changes go through Commands"); consistency with Today.
   Tag: FIX
   Done: ✓ 20b0c49

5. [Medium] A yes/no tracker reads as "done" on the widget after she answered "No" on Today
   Where: App/MiraWidgets/WidgetReader.swift:76 (`value = t.total(on: today)`), TrackerWidget.swift:241-246 (done when `value > 0`), App/Shared/MiraIntents.swift:176 (the once-a-day guard uses `total`); compare Today/TrackerTiles.swift:76-86 (Yes/No buttons, the selected one is `latest?.value`)
   Now: On Today, each Yes/No tap adds a log and the latest one counts. If she taps Yes and then No, Today shows "No" and the widget shows "done today". If she taps Yes twice, the total is 2. The widget's "+ Done today" button and its guard check the sum, while Today checks the last answer.
   Should: Add one Query, for example `queries.checkAnswer(t, on:)`, that returns the latest value. Today, the widget snap, the inline/accessory text (TrackerWidget.swift:150) and the intent guard all use it. Source: consistency with Today; the "add a query" rule.
   Tag: FIX
   Done: ✓ 20b0c49

6. [Medium] `WidgetReader.snap` re-derives every tracker's look, goal, step and label, apart from Today's tiles
   Where: App/MiraWidgets/WidgetReader.swift:72-140 (look, tint, step, stepLabel, goal defaults), :224-228 (the month "coming up" works out its own "N days" instead of using DayCount); compare Today/TrackersGrid.swift:105-230 (water `goal ?? 8`, steps `goal ?? 15_000`, mindful `goal ?? 20` with a +2 step, sleep `goal ?? 8`), Today/TrackerTiles.swift
   Now: The same tracker gets two sets of defaults. For example, a mindful tracker with no goal shows "of 20m" on Today, but the widget has no goal (WidgetReader.swift:130 sets only the tint and the step). The step amounts and step labels are written separately in each place. This is the drift that produced the countdown bug and the "number" total mismatch (today-architect 3 and 12).
   Should: Add one domain type, for example `TrackerFace` in MiraDomain, built by a Query from a Tracker and a day. It returns the look, value, goal, unit, step, step label and whether the tracker takes a tap. Today's tiles, WidgetReader and the Watch all read it. The month list should use `DayCount`. Source: the "add a query" rule; the "Today vs widget" consistency the earlier findings rely on.
   Tag: FIX
   Not done: one TrackerFace type for Today, the widgets and the Watch is a refactor of Today's tiles (TrackersGrid, TrackerTiles). Narrower fixes went in (20b0c49): Health trackers get Today's goal defaults, and the month list uses DayCount.

7. [Medium] The widget's "N tasks left" is a fourth definition of today's tasks
   Where: App/MiraWidgets/WidgetReader.swift:29-30 (`tasks` is every task, timed ones included, and timed tasks are also in `schedule`), Snapshots.swift:27 (`openTasks`), TodayWidget.swift:111, :271, :289; compare Today/TodayCards.swift:444-445 (untimed only) and MiraDomain/Queries.swift:78-82 (`taskCount(on:)`, which is unused)
   Now: A timed task is counted under "tasks left" and also listed in the widget's schedule. The count differs from the Today card's. today-architect 6 lists three definitions; this widget is a fourth that it didn't list.
   Should: Read the count and the task list from the same Query that Today uses, once today-architect 6 settles its scope. Source: the "add a query" rule.
   Tag: FIX
   Done: ✓ 20b0c49

8. [Medium] Three copies of the refresh policy, and the Project widget doesn't roll over at midnight
   Where: App/MiraWidgets/GlanceWidgets.swift:241 (Project: `.after(now + 1h)`, no midnight cap); HabitsCaptureWidgets.swift:22-28 (`ReadProvider`: 30 min or just after midnight); TrackerWidget.swift:40-43 (the same rule copied); TodayWidget.swift:49-53 (15 min or midnight, a third copy)
   Now: Each provider writes its own `startOfDay + 86_400 + 60` calculation. The Project widget refreshes hourly with no midnight cap. Its "next step" comes from `nextTask(of:)`, which depends on the day, so it can show yesterday's state for up to an hour after midnight. `TrackerEntry.today` defaults to `LocalDay.today()` (TrackerWidget.swift:28), a second source of "today" next to `commands.today()`.
   Should: Add one `WidgetRefresh.next(after:every:)` helper that every provider uses, always capped at just after midnight. The entries should take `today` from the reader only. Source: consistency between providers; midnight rollover.
   Tag: FIX
   Done: ✓ 20b0c49

9. [Medium] Nothing tests what the widgets read or what the intents write
   Where: App/MiraWidgetSnapshots/WidgetSnapshotTests.swift:29-165 (draws only `Sample` snaps); no tests in Packages/MiraKit/Tests cover WidgetReader or any intent; WidgetReader sits in the app-extension target (project.yml:91-96), so `swift test` can't reach it
   Now: The reader holds real logic: countdown words, thing lines, habit notes, the month pencil, and which trackers are picked. The intents hold guard rules. Neither has a test. The bugs in findings 4-7, and the earlier countdown bug, would each have been caught by a reader test against a small store.
   Should: Move the snapshot building, everything except `applyPalette`, into MiraDomain (for example `WidgetQueries`) so it can be tested with an in-memory store, as HiddenCalendarTests does. Move the intents' write rules into Commands (finding 4). Add tests for: a countdown date that has passed, a yes/no answered No, an amount habit tap, preferences read from the App Group (settings-architect 1), and an intent run against a store that couldn't open (finding 2). Source: README layering (MiraDomain holds Queries and Commands and their tests).
   Tag: FIX
   Done in part: ✓ 20b0c49 adds tests for the shared rules (habit tap, latest answer, shared readings and sky, nudge plan) and for the store opening. Not done: moving WidgetReader into MiraDomain so `swift test` can reach it.
