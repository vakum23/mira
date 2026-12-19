# Mira soundness audit (Dec 18, main @ b560646)

Read-only review of the code on `main`. Nothing was changed, built or installed. I couldn't compile
here (the cloud machine is Linux), so this is a careful read plus searches, not a tap-through.

## Verdict

Mostly sound. The code is clean: no stubs or fake services in normal use, no TODO/FIXME, no
"coming soon", no "free plan" or paid wording, and Spotify, the first-week review and Handwriting
mode in notes are really gone. Every change goes through one write path with Undo.

**Biggest risk:** if Mira ever can't open its data (most likely after a future data-format change),
it crashes on every launch with no way out. The way the data versions are set up makes that
future change easy to get wrong.

**Most visible problem:** the weather on Today never shows for a real user, because nothing ever
asks for location.

## Ranked list

### High

1. ✓ (Dec 19, fixed: asked in the welcome and in Settings › Weather) **Weather never appears.** Nothing in the app asks for location, so the weather chip and sunset
   on Today stay empty outside the sample day.
   `MiraServices/Connections.swift:28` (`connectSky` is never called), `MiraFeatures/Today/TodayView.swift:62`.
   Fix: ask for location in the welcome (next to Calendar and Health) and add a Weather row in Settings › Connections.
2. ✓ (Dec 19, fixed: tries again, then keeps the old file aside and starts fresh, with a sheet to share the copy) **Crash on every launch if the data can't open.** No recovery screen.
   `App/Shared/SharedStore.swift:25` (`fatalError`).
   Fix: show a "Mira can't open your data" screen, move the bad file aside, and offer export.
3. ✓ (Dec 18, fixed in 2c6f7c9: V1 to V4 list frozen copies; freeze V5 the same way before the next model change) **Data versions share today's model classes.** Versions 1 to 4 all list the live `Entry`, `Project`,
   `Habit`… types, so the next change to one of them without a frozen copy will make existing stores
   unrecognisable, which triggers item 2.
   `MiraModel/Schema.swift:9-68`.
   Fix: before the next model change, freeze each version's models as nested copies (V1/V2 already
   do this for trackers and collections) and keep the migration test running to the current version.

### Medium

4. ✓ (Dec 19, fixed: all of them wait in the one Trash with Restore; Empty Trash deletes them for good) **Many deletes have only a few seconds of Undo.** Deleted pages, projects, collections, people and
   lists never show in Trash (Trash lists tasks, events and notes only), so once the toast closes there
   is no way back. They also never get purged.
   `MiraDomain/Filing.swift:479`, `Commands.swift:347`, `LibraryCommands.swift:211, 298`, `Lists.swift:51`;
   Trash query `Queries.swift:118`.
   Fix: list them in Trash with Restore, and purge them with the rest.
5. ✓ (Dec 19, fixed: every kind of record, plus your name, settings and Claude key) **Delete everything misses things.** It keeps what Mira learned from corrections and the "Mira did"
   list, and your name and settings.
   `MiraDomain/DataTransfer.swift:104`.
   Fix: also delete `FilingRule` and `MiraAction` and reset preferences. Check on a second device that
   the delete reaches iCloud (it uses bulk deletes).
6. ✓ (Dec 19, fixed: trackers and logs, pages with their handwriting, and item notes, tags and ratings) **Export isn't a backup.** It leaves out trackers and their logs, handwriting pages, and item
   notes, tags and ratings, and Mira can't import its own export.
   `MiraDomain/DataTransfer.swift:8-70`.
   Fix: add those, or call it "Export a summary".
7. ✓ (Dec 19, fixed) **Dead button: iPhone Calendar › Month, the + on the selected day's card does nothing.**
   `MiraFeatures/Calendar/CalendarPages.swift:1190` (`add: {}`).
   Fix: pass the add action into `MonthPage` from `CalendarView.swift:96`.
8. ✓ (Dec 19, fixed: left-handed, the notebook bar mirrors) **Left or right hand changes nothing.** It's asked in the welcome and in Settings but nothing reads it.
   `MiraDesign/Preferences.swift:40`, `Onboarding/OnboardingView.swift:237`, `Settings/SettingsView.swift:750`.
   Fix: put the notebook tools on the other side for left-handed people, or drop the question.
9. ✓ (Dec 19, fixed: says whether it syncs, from iCloud and how the data opened) **Account card says things that aren't true.** "Sign in to … sync with your other devices" and
   "Syncs with iCloud" don't depend on signing in. If iCloud fails to open, Mira quietly falls back to
   this device only (`SharedStore.swift:21-24`) and still says it syncs.
   `Settings/SettingsView.swift:340-347`.
   Fix: show the real sync state; sign-in copy only about the name.
10. ✓ (Dec 19, fixed: a "Sample day · not saved" badge while it's kept on) **Sample day loses what you write (test builds only).** It lives in memory, and only Settings shows
    it's on, so notes written on it vanish when Mira closes.
    `App/Mira/MiraApp.swift:50-63`, `Settings/SettingsView.swift:1058`.
    Fix: a small "Sample day" badge on every screen while it's on.

### Low

11. ✓ (Dec 19, fixed: whole words, longest title wins) **"finished …" can mark the wrong thing.** It matches any collection item whose title appears anywhere
    in the line, so a book called "It" is marked finished by "finished writing".
    `MiraDomain/Filing.swift:239-243`. Fix: match whole words and prefer the longest title.
12. ✓ (Dec 19, fixed) **Edit collection: Undo doesn't undo a changed catalogue.** The view sets it outside the command.
    `Library/CollectionSheets.swift:308-312`. Fix: move it into `update(collection…)`.
13. ✓ (Dec 19, fixed: a toast in each case) **Silent failures.** Catalogue search offline looks like "no results" (`MiraServices/Catalogues.swift:72`);
    an unreadable import file does nothing (`Settings/SettingsView.swift:1010`); some adds swallow errors
    (`try? session.perform` in `CollectionSheets.swift:448, 546`). Fix: a one-line toast in each case.
14. **Inbox "File these":** you chose "Hide these" (call-out 20), but Mira's button files them for real,
    so the label was kept. Needs your yes.

## Dead code (safe to delete) ✓ (Dec 19: all deleted; the gallery deleted, not gated)

- Views nothing uses: `AddLine` (`Vision/VisionView.swift:916`), `ProgressBar` (`VisionView.swift:427`),
  `PencilMark` (`Notebook/NotebookView.swift:1886`), `ThingRow` (`Calendar/CalendarData.swift:93`),
  `WeekDots` (`Vision/HabitsAndAnytime.swift:426`).
- Functions nothing calls: `noteTopics` (`LibraryCommands.swift:8`), `toggleTag` (`LibraryCommands.swift:359`),
  `thingProgress` (`TrackerCommands.swift:54`), `isConfident` (`MiraParse/Refiner.swift:45`).
  (`connectSky` is unused too, but should be used: item 1.)
- Settings fields nothing reads: `aiPlace`, `privacyCloud`, `autoTimeZone`, `keepHomeTime` (`Preferences.swift:70-76`).
- `FoundationGallery.swift` (332 lines, a design test page) ships in release builds; only an Xcode preview opens it. Gate it to debug or delete.
- Removed features: only a stale comment remains (`Library/LibraryView.swift:644`, "Handwriting | Text").
  The statuses-to-tags upgrade code must stay: it moves old data.

## Checked and fine

- Force unwraps and `try!`: every one is on a fixed value or already checked; `try!` is only in the sample world.
- List line edits check the index first. No list access on empty arrays in normal use.
- Deleting a task or event goes to Trash with Undo; Empty Trash waits for the toast before it purges.
- Missing TMDB key: film and TV collections become photo lists and say so.

## Not built yet (not dead ends, just missing)

56 of 286 prototype actions are still marked "not yet" in `Design/audit/behaviours.md`, for example
birthdays from Contacts, your own Anthropic key, Plan my day suggestions, editing multi-day events,
PDF of a date range. As far as I could see none of them shows a button that does nothing, but I
didn't tap through every screen.
