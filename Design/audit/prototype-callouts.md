# Things in the prototype that may not work as they should

astrid (2026-12-18): "the prototype isn't perfect; keep a list of anything that doesn't work
as it should, and I'll review it." Add an item whenever the sweep finds one. Until astrid
decides, the app keeps the prototype's behaviour, unless the prototype is plainly a
mock-up shortcut (fixed data, fake toasts).

For each item give: where it is (route + action), what the prototype does, why it seems
wrong, and what Mira could do instead.

| # | Where | Prototype does | Why it seems off | Suggestion | astrid's call |
|---|-------|----------------|------------------|------------|---------------|
| 1 | Today › trackers (`tracker.steps`, `tracker.pages`, `tracker.ep`, `tracker.mindful`) | Adds 1,500 steps, 10 pages, an episode or 2 minutes with no toast and no Undo | A stray tap can't be taken back (there is no minus) | Mira keeps a quiet "Logged" toast with Undo for these. Water matches the prototype (quiet until the goal) || Yes, quiet "Logged" toast with Undo (Dec 18) |
| 2 | Today › tasks (`task.toggle`) vs schedule (`sched.toggle`) | Ticking a task toasts "Done" on iPhone only; ticking a schedule line toasts "<title> · done" everywhere | Two rules for the same tick | Mira copies both as they are for now; one rule would be simpler || One rule for ticks (Dec 18) |
| 3 | Calendar (`cal.dayTab`, `cal.weekTab`, `cal.monthTab`, `cal.q`, `jump.m`, `move.m/h/pick/th/tm/ap/dur`), Library (`nb.ovm`, `cl.page`, `nb.toolS`) | Handlers exist but nothing triggers them | They inflate the sweep and confuse the audit | Delete them from the prototype; I've marked them n/a || Leave the prototype as is; don't build unused handlers (Dec 18) |
| 4 | Calendar › Calendars sheet (`cal.rename`, `cal.newCal`) | Renames device calendars and adds new ones | Mira only reads Apple Calendar and never copies or edits it | Leave out of Mira, or mark as future || Keep as is: Mira only reads Apple calendars, never copies or edits them (Dec 18) |
| 5 | Calendar › weekly reset (`reset.open` "Let go") | Deletes the task | Everywhere else Let go keeps it with a let-go status | Match the app's Let go || Let go deletes the task (keep its Undo) (Dec 18) |
| 6 | Calendar › lists (`ml.new`, `ml.rename`) | Creates a list with no name and accepts an empty title | Nameless lists can't be told apart | Mira asks for a name (kept) || Yes, ask for a name (Dec 18) |
| 7 | Calendar › lists (`ml.edit`) | Emptying a line deletes it, silently apart from the toast | Hidden behaviour | Mira refuses an empty line; Delete is its own action || Yes, refuse an empty line (Dec 18) |
| 8 | Calendar › lists (`ml.anytime`) | Lowercases the line it sends to Anytime | "Ember Year" becomes "ember year" | Keep her casing (Mira does) || Keep her casing (Dec 18) |
| 9 | Calendar › day view (`cal.toNotebook`) | Toast "Older pages open in the Notebook on iPad", even on iPad | Mock-up copy | Mira opens the Notebook || Open the Notebook (Dec 18) |
| 10 | Calendar › tasks (`cal.task`) | Only a tick on a past day toasts ("Checked off"); the late time is fixed to Dec 17 | Inconsistent | One rule for ticks (see 2) || One rule for ticks (Dec 18) |
| 11 | Library › contacts (`pp.import`) | Saves the first name only, but filters the picker on full names | The same contact can be imported twice | Store the full name || Store the full name (Dec 18) |
| 12 | Notebook (`nb.undoLine`, `nb.del` with items) | Only removes tasks | A line that became an event, note or habit stays filed | Remove whatever the line made (Mira does) || Remove whatever the line made (Dec 18) |
| 13 | Notebook settings (`nb.def`) | A switch that can't be turned off | Confusing control | A "Use for new pages" button || "Use for new pages" button (Dec 18) |
| 14 | Notebook settings ("First-week review") | Off by default, named as if temporary | Mira calls it "Check before adding" and has it on | Pick one name and default || Remove the first-week review setting entirely; the review sheet before filing covers it (Dec 18) |
| 15 | Notes (`nt.new`) | Stores "write here…" as the note's first line | Cards show it as content | Use a placeholder (Mira does) || Placeholder (Dec 18) |
| 16 | Notes (`nt.addTopic`) | Leaves an empty "New topic" behind if you don't rename it | Litter | Only add a topic once it has a name (Mira does) || Only add once named (Dec 18) |
| 17 | Notes (`nt.rename`) | Renaming to an existing topic merges the two silently | Surprising | Say so, or refuse || Mira asks "Merge into …?" (Merge / Cancel) before merging, with Undo after (Dec 18) |
| 18 | Notes / collections (`nt.pin`, `cl.rate`, `cl.made`) | No Undo or no feedback, unlike every other change | Inconsistent | Mira gives Undo || Give Undo (Dec 18) |
| 19 | behaviours.md itself | A few rows are misattributed by the script (`ml.add` "Line removed", `nb.addInk` "Nothing new to parse", `cl.untag` shake, `cl.delCol` "Added to") | Misleading checklist | Corrected in the notes under those rows || Internal checklist fix, nothing for astrid (Dec 18) |
| 20 | Inbox (`ib.fold`) | The button says "File these" but only folds the list | The label promises filing | Either file them, or call it "Hide these" || Call it "Hide these" (Dec 18) |
| 21 | Settings (`tr.*`, `trash.*`) | Two different Trash screens, with different caps and copy | Two places for one thing | One Trash, in Settings › Data (Mira has one) || One Trash (Dec 18) |
| 22 | Settings (`set.hour`, `set.week`, `set.reset`) | Controls that change nothing | Dead in the mock-up | Wire them to real settings or drop them || Wire to real settings or remove (Dec 18) |
| 23 | Pickers (`pk.*`) | Custom wheels and steppers | You chose Apple's time wheel on Dec 18 | Keep Apple's wheel (Mira does) || Apple's wheel (Dec 18) |
| 24 | Inbox (`ib.typed`) | An empty "Type it" files a demo line | Mock-up shortcut | Do nothing on empty (Mira does) || Do nothing on empty (Dec 18) |
| 25 | Onboarding (`ob.sign`) | Welcome won't go on without Sign in with Apple | Blocks people who don't want an account | Make sign-in optional (Mira does) || Sign-in optional (Dec 18) |
| 26 | Settings (`set.contacts`, `set.signout`) | "Import" / "Log out" in mixed case and words | Doesn't match the rest | "Birthdays from Contacts" / "Sign out" || Yes (Dec 18) |
| 27 | Confirm sheets | The danger button has focus, so Return deletes | Easy to delete by accident | Return never deletes; Esc cancels (Mira does) || Yes (Dec 18) |
| 28 | Edit sheet (`edit.kind`) | Only Task or Event | Habits, notes and projects can't be made here | Offer the same choices as Add || Yes, same choices as Add (Dec 18) |
| 29 | Calendar (`cal.del`) | Deleting a repeat from one day deletes the whole series | Surprising and hard to spot | Only that day, with "Delete the whole series" as its own choice (fixed in d3b8c7c as a bug) || Yes (Dec 18) |
| 30 | behaviours.md itself | The script pinned some actions to the wrong screen (`set.week` under Calendar, `ob.sign` under Settings) | Misleading checklist | Noted under those rows || Internal checklist fix, nothing for astrid (Dec 18) |

## Applied in the app (Dec 18)

1 already in place ("Logged" with Undo). 2, 10: one rule, `MiraSession.tick`: quiet everywhere;
a toast only where the ticked thing leaves the screen (Vision's next step, Anytime). 5: Let go in
the weekly reset deletes, with Undo. 13: "Use for new pages" in the page's paper menu; new pages
take that paper (Settings › Paper now has Grid too). 14: the "Check before adding" switch is gone;
the review before filing always shows. 17: "Merge into …?" before a topic merge. 18: stars and
tags act at once with Undo; pin already had it; "made N times" waits on a schema change. 20: Mira's
button files the lines for real, so it keeps "File these". 22: Settings › AI's "What Ask may read"
switches now limit Ask (they did nothing before); the rest were already wired. 25: sign-in was
already optional ("Not now"). 26: "Sign out" in place; "Birthdays from Contacts" comes with the
Contacts import. 28: the editor offers Habit and Project too; Save turns the item into one, with
one Undo.

## Added Dec 19 (from the state sweep)

| # | Where | Prototype does | Why it seems off | Suggestion | astrid's call |
|---|-------|----------------|------------------|------------|---------------|
| 30 | Calendar sheet week start (`calendar.js:886`) | Offers Sunday and Monday; Settings offers all 7 days | Pick Saturday in Settings and the sheet shows nothing selected | The same choices in both places (Mira: Mon, Sun, Sat) | |
| 31 | Settings › Apple Health (`system.js:565`) | A switch to turn Health off | An app can't revoke its own Health access, so the switch would lie | Keep Mira's "change it in the Health app" line | |
| 32 | Account and Data (`system.js:576, 504`) | "iCloud synced just now", "Backed up …" are fixed text | Not true in every state; Mira has no separate backup | Mira shows the real sync state and no backup line | |
| 33 | Welcome Health and Calendar steps (`system.js:825, 853`) | Show "connected" whatever she answers | Misleads after a no | Show the real answer, with how to turn it on later | |
| 34 | Start the day "Hide for today" (`components.js:339`, `today.js:190`) | Shows "Started undefined · no intention today" | A placeholder for an empty field | Hiding the card hides the strip too | |
| 35 | Tracker buttons at their cap (`today.js:165-169`) | Water at 12, pages at the book's end, episodes at the end: the button stays and does nothing | A dead button | A done state instead of the button | |
| 36 | "Added at 12 PM · tap to set the time" (`core-sheets.js:41`) | The toast can't be tapped | It promises something that doesn't happen | Open the editor, or drop the words | |
| 37 | Person page gifts and notebook lines (`library.js:1121, 1132`) | Matches part of a word ("Al" in "also"), and "Gift for Maria" never matches "maria" | Wrong matches, missed ones | Whole words, ignoring case | |
| 38 | Settings › AI › Proactivity (`system.js`) | "Hands-on: plans ahead and offers to move things" | Nothing in the prototype behaves differently from Helpful | Mira says "Like Helpful for now" until Plan my day gives it something real to do. Or drop it to two choices? | |
| 39 | New project and project edit (`core-sheets.js:40` opens `project-new`; `placeholders.js:39` lists `project-edit`) | Neither sheet is drawn; the project page shows "Why" and "Done means" and the list groups by area, but nothing sets them | In Mira a project's area, "done means" and links can't be set at all, so those parts of the page never show | Add them to the project sheet: Area as chips (as the item editor does, `edit-capture.js:61`), "Done means" as one line under Why, links as a short list | |
