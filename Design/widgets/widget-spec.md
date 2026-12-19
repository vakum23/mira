# Mira widgets: build spec

Approved by astrid on Dec 18, 11:15 PM PT ("i like this current design system and the direction the widgets are going… do whatever you see fit"). They want it on TestFlight by morning.

**Visual reference (the spec for look):** https://claude.ai/artifact/XpTkVVL7C5t6FyxgUa3cng. Every Home widget is drawn there in light and dark, plus the Lock Screen, StandBy and inline versions. Match it the same way the app matches the prototype.

**Replaces** the current MiraWidgets lineup (Today, Habits, Countdown). Keep the widget `kind` strings of widgets that survive (Today, Habits) so placed widgets don't vanish.

## Rules for every widget
- MiraTheme colours and fonts only: paper and card, Fraunces for titles and numbers (italic for headings), Inter for labels (10.5 pt caps, amber, tracked), and Caveat in acc-ink for Mira's pencil notes. Card corner radius follows the system widget shape. Use `containerBackground` with the card colour (warm-page colour for Today large/XL, Mira noticed and Notebook).
- Light and dark both follow the app's theme tokens. Lock Screen and StandBy use `.widgetRenderingMode` (accented/vibrant): no fills; text plus simple stroke drawings, as in the mock.
- Interactive buttons use App Intents (iOS 17+): `MarkDoneIntent`, `LogHabitIntent`, and new `LogTrackerIntent(trackerID, value)` and `IncrementTrackerIntent(trackerID, by)`. Every change goes through MiraDomain Commands (same rules as the app) and returns an Undo. After an intent, call `WidgetCenter.reloadAllTimelines()`.
- No derived numbers cached for widgets: the timeline provider runs queries on the shared store.
- Copy: sentence case, plain words, show nothing for an empty field. Mood faces are the prototype's mood orbs (`moods.js`), never emoji.
- Apple Health and calendar-fed trackers never show a + button (Health fills them in).
- Pickers in "Edit widget": a dropdown (AppEntity query) for anything that can grow (which tracker, which project). No date chips.
- Empty states: each widget has one, in Mira's voice, that opens the place to set it up.

## Lineup (build in this order)

1. **Today** (kind: keep existing)
   - Small: day label, next event time (big Fraunces), title, Mira's pencil note, "3 tasks left".
   - Medium: date column (weekday, big italic day, "Up next" + time/title + "in 18 min" pencil) | 3 open tasks with tap-to-check circles, "+ 2 more in Today".
   - Large: "Thursday, Dec 17" + weather, schedule rows from the last finished one forward with the amber now-line, pencil margin notes under rows, one open task with a check at the bottom.
   - Extra large (iPad): three columns: schedule | tasks and habits with checks | a stack of up to 4 tracker tiles.
   - Lock rectangular: "Up next · 2:00", title, pencil note. Lock inline: "Thu 17 · design review at 2" (or "Leave by 6:05 for bible study" when a leave-by note exists).
   - StandBy: Up next big, with the next event in pencil underneath.

2. **Tracker** (one widget, configurable; "Which tracker" dropdown; medium/large take up to 4, XL up to 8)
   - Small, per kind: mood (orb face + label + "logged 12:40"; if not logged today, a 4×2 grid of 8 faces to tap, "How are you?"); countdown (soft amber card, big number, "days until", italic title); number (big value, "of 8 glasses", segment bar, "+1 glass" button using the tracker's step and unit); Apple Health (amber ring, value, "of 15,000 · Apple Health", no button); thing (reading/watching: see medium).
   - Medium, single thing: cover (Open Library / TMDB art), kind label, italic title, "page 142 of 320", progress bar, pencil "24 pages yesterday", buttons "+10 pages" (step configurable) and "Finished" (asks in app "Mark as finished?").
   - Medium, several: 4 lively tiles, each tinted by its tracker colour (mood teal, water blue, steps amber, thing uses its cover full-bleed with white text and a progress line). Tile shows an icon-sized visual (orb, filling glass, ring, cover) plus the value.
   - Large ("This week"): weekday header, one row per tracker: label + today's value on the left, 7-day strip on the right (mood = small orbs, future days dashed circles; numbers = bars, today full colour, past days 50%). Footer: one pencil observation ("calm 4 days running") and the +1 button of the first number tracker.
   - Extra large: 8 trackers in two columns of the large layout.
   - Lock circular: countdown number + "days"; mood face (stroke drawing); ring with value (Health/number). Lock rectangular: name, value, one sub-line. Lock inline: "15 days to New Year's Day".

3. **Habits** (kind: keep existing). Medium: "Habits · 2 of 3 today", rows with check buttons (`LogHabitIntent`), pencil streak or "1 of 3 this week" on the right. Small: the first 3 as rows. Lock rectangular: "Habits · 2 of 3" + names ticked. Lock circular: ring of done/total.

4. **Quick capture.** Small: "Jot it down" + 2×2 buttons Write / Speak / Snap / Scan page, each deep-linking to that capture mode; results land in Inbox. Lock circular: pen glyph opening Write. Also a Control Center control and Action button intent "Jot it down" (ControlWidget, iOS 18).

5. **Mira noticed.** Medium only. Kind label, one observation in Fraunces, a pencil reason line, two answer buttons from the noticing (e.g. "Pick a date" opens the app's date picker; "Move to anytime" runs the command). Lock rectangular: the observation only.

6. **Week** (large). "Next seven days": one row per day, weekday caps + day number (today in amber), first item and a quiet sub-line ("then 3 more events · 3 tasks").

7. **Month with moods** (large, extra large). Month grid, past days show that day's mood orb, today highlighted in acc-soft, future days are numbers on a well colour with an amber dot when something is planned. XL adds a "Coming up" column (3 next dated things) and one pencil line about the month ("mostly calm this month, tired on Mondays", from the Mira noticed engine; omit if none).

8. **Project** (small). Area kind label, italic project title, progress bar, "4 of 10 steps", "next: venue shortlist". Project picked via dropdown.

9. **Notebook page** (medium). Today's page on warm paper with the pink margin rule, the last 3 handwritten lines in Caveat (rendered from strokes or their recognised text), "Tap to keep writing" opens the Notebook on today's page.

10. **Inbox** (Lock rectangular): "Inbox · 4 to file", where they came from.

## Families summary
| Widget | Home | Lock | Other |
|---|---|---|---|
| Today | S M L XL | rect, inline | StandBy |
| Tracker | S M L XL | circular, rect, inline | StandBy (small) |
| Habits | S M | rect, circular | |
| Quick capture | S | circular | Control Center, Action button |
| Mira noticed | M | rect | |
| Week | L | | |
| Month with moods | L XL | | |
| Project | S | | |
| Notebook page | M | | |
| Inbox | | rect | |

## Done means
- Every widget renders in light, dark, tinted and Lock Screen modes, with real data and with an empty store, at the default and largest text sizes, with nothing cut off (check iPhone and iPad sizes, including XL on astrid's iPad).
- Every button changes the store through a Command, updates the widget within a second, and the change shows in the app.
- Widgets added to the TestFlight build, with snapshot tests of each family where the build thread already has them.
