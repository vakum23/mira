# Feature review: where each part stands (Dec 20)

Each finding in parts 01–12 is marked in its own file with "Done: ✓ <commit>", "Held for astrid" or
"Not done: <reason>". "Findings" counts every tagged finding, FIX and the rest; a finding can be done in part
and appear under both Done and Not done.

| Part | Findings | Done | Held for astrid | Not done (or in part) |
|---|---|---|---|---|
| 01 Today | 47 | 42 | 3 | 1 |
| 02 Calendar | 42 | 42 | 0 | 0 |
| 03 Notebook | 43 | 41 | 1 | 2 |
| 04 Inbox and parsing | 45 | 40 | 3 | 5 |
| 05 Vision | 45 | 40 | 6 | 2 |
| 06 Library | 37 | 33 | 1 | 5 |
| 07 Ask and Search | 49 | 46 | 2 | 2 |
| 08 Settings and welcome | 42 | 37 | 4 | 1 |
| 09 Nebula import | 25 | 21 | 4 | 0 |
| 10 Widgets | 24 | 20 | 2 | 5 |
| 11 Watch | 27 | 23 | 2 | 1 |
| 12 Mac | 24 | 21 | 3 | 0 |

Checks on main (57923d0): 459 package tests pass; the iOS (with widgets), Watch and Mac builds succeed; the
iPhone Today check passes on a fresh iPhone 17 at default, Large and XXL text in light and dark
(Design/compare/iphone-today/).

## Calendar (part 2)

Astrid's iPhone screenshot (Dec 19: hour labels and times wrapping, events not drawn as blocks) went first,
together with the Calendar's architect 1–3, 6, 7, 11 and 12 and UI 1: one day timeline that Today, Calendar,
Plan my day, Close out and the counts all read. The other FIX items (designer 1–15, UI 2–15, architect 4, 5,
8, 9, 10) followed in a46d4e7 and b269922; UI 6 was already done by e7580c3. One thing still to check on a
device: the widgets now read device events with the app's calendar permission (architect 8).

## Not done, and why

Disagreements: none. Could not reproduce: none. The rest wait on something:

- **Needs a schema change or new stored data**
  - Notebook: typed text where you tap needs a stored place for each typed line. Held for astrid.
  - Notebook: one item marked "needs V6". Schema V6 now exists, so it can be picked up.
  - Inbox: a source line for voice, Watch and typed captures needs a stored capture origin.
- **Needs a bigger rework than one pass**
  - Inbox: four parse items (AI date guess, derived marks, one take-back, model vs checkbox) need the parse
    pipeline reworked.
  - Library: one shared cover view, the cover cache (CoverStore), and moving `thingProgress`/`countLabel`.
  - Widgets: one TrackerFace type for Today, widgets and Watch.
  - Widgets: moving WidgetReader into MiraDomain so it can be tested.
- **Owned by another part's files**
  - Vision: Today's habit rows and Today's "All" link. The shared fixes are in place for Today to use.
  - Library: the importer, which moved to part 9.
  - Settings: the Claude key control, which lives on the AI page.
- **Partly done**
  - Library: `follow` still soft-deletes its spare tracker.
  - Ask: Inbox still reads its own 7-day list.
  - Ask: changes made from Ask still live in an in-memory log.
- **Needs a design first**
  - Widgets: answer buttons on Mira's noticings (the noticer gives no answers yet).
- **Needs a simulator run that was paused for memory**
  - Widgets: the tinted snapshot column and new compare shots.
- **Not possible on watchOS**
  - Watch: Capture can't open dictation by itself. watchOS has no API to show text input from code, so it
    still takes one tap on the text field. "Hey Siri, add to Mira" now works on the Watch instead.
- **Waiting on astrid's go-ahead (held)**
  - The Today, Vision, Settings, Nebula, Widgets, Watch and Mac items marked "Held for astrid" in each file.
    For example: Mac ⌘1–4 and the ⌘K search sheet, widget wording and the Scan page, and the Watch Undo button.

## Steps only astrid can do

- CloudKit Console: Deploy Schema Changes to Production (Project.finishedAt and the V6 fields).
- Apple Developer portal: turn on Push Notifications for the Watch app's App ID (…watchkitapp). Then two
  lines go in Config/Local.xcconfig, shown in Local.xcconfig.example, so the Watch gets iCloud pushes.
