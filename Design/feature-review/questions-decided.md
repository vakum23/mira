# Mira review: questions for astrid

> DECIDED 2026-12-21 by astrid: the designer's pick wins wherever the prototype has bad UI. Build every "My pick" below as written. Q10 and Q26 get a designer mock first, which does not need astrid's approval.

Dec 19, 2026 · @astrid

The designer, UI expert and architect reviews found about 420 inconsistencies across 13 features. Most went straight to the engineers. These 33 change how something looks or add a flow, so they need your call. Each one has my pick. Reply “your picks” to accept them all, or name the numbers you’d change. Anything new gets a mock before it’s built.

## Today and Notebook

- **Q1. Show tile on Today.** The prototype has a one-tap “Watched it” button, an “Up next · ep. 5” line and episode dots. The app shows “ep. 4 of 8” and a “Log episodes” sheet with +10 / +20 / +50. My pick: bring back the prototype tile.
- **Q2. How a book tile logs.** A book added through the new tracker flow asks which page you’re on. A built-in reading tracker adds +10 pages to a running total. My pick: always ask for the page you’re on, and keep “+10 pages” as a quick button that moves your page forward 10. Tapping the cover opens the book either way.
- **Q3. Editing a tracker.** Adding a tracker goes step by step, with Cancel and Next at the top. Editing opens one long page with Save at the bottom and two ways to cancel. My pick: Edit opens the same steps, already filled in, with Cancel and Save at the top.
- **Q4. Coloured typed text in the notebook.** The Text tool offers ink colours, but typed lines always stay navy. My pick: the Text tool shows fonts only, with no colours. Coloured text can come later if you want it.

## Capture and Inbox

- **Q5. Voice and photo capture.** After Parse on a notebook page, you can fix each line (tick, words, type) before anything is added. Voice shows read-only rows, and photo shows only ticks. My pick: voice and photo get the same editable rows as Parse.
- **Q6. Where Siri puts something with no day.** “Buy seeds” goes to today from Add and from voice, but to Anytime from Siri and the notebook. My pick: Siri works like Add, so it goes to today unless you say “someday” or “anytime”. The notebook stays as it is.
- **Q7. “Couldn’t read this” card in Inbox.** The app has “Type it” and “Let it go”. The prototype has “Yes, that” (when Mira has a guess) and “Type it”, and the × deletes. My pick: match the prototype and drop “Let it go”.

## Vision and Library

- **Q8. Archived habits.** Once you archive a habit and the toast goes away, there’s no way to see it or bring it back, and a habit can’t be deleted. My pick: an “Archived” fold at the end of Habits with Unarchive, and Delete in the habit’s ⋯ menu, as the prototype draws it.
- **Q9. Managing areas.** Areas can be added but never renamed, archived or deleted. On iPhone the prototype has an Areas tab. My pick: add that tab, and let an area’s page rename, archive or delete it from its ⋯ menu.
- **Q10. Project page extras.** The prototype’s project page has “Suggest more” for milestones, a Sprint card (“day 11 of 30”) and a Log of what got done. The app has none of them. My pick: build all three as the prototype draws them, with a mock first.
- **Q11. Note previews.** The prototype shows note previews in your handwriting font. Notes are now text only, and the app shows them in plain Inter. My pick: keep the handwriting look on previews, and use the prototype’s serif in the note editor.
- **Q12. Finishing a book in Library.** Today asks “Mark as finished?”. In Library, finishing means picking a tag from a dropdown, with no question and no stamp. My pick: the item sheet gets one button named after the finish (for example “Read it”) that asks the same question as Today and shows the stamp.

## Ask, Search and Siri

- **Q13. “Plan my day” in Ask.** Asking “plan my day” lists today’s items, but it doesn’t offer the Plan my day card that Today shows. Moves you accept there don’t appear in What Mira did. My pick: Ask answers with the same card, and its moves show in What Mira did.
- **Q14. Asking Mira through Siri.** Siri can add things to Mira but can’t ask it a question. My pick: add “Ask Mira” to Siri.
- **Q15. A Dates group in Search.** The prototype’s Search has a Dates filter (birthdays, deadlines, days). The app has none. My pick: add it.
- **Q16. Ask’s rewording and “Quiet”.** Setting nudges to Quiet also stops Ask from rewording its answers, and nothing says so. My pick: stop linking the two, so Quiet only affects reminders.

## Settings, welcome and Nebula import

- **Q17. Settings that follow you to other devices.** Right now every setting stays on the device where you set it, so a new iPad shows the welcome again and starts the week on Monday. My pick: your name, week start, awake hours, Start and Close out, theme and “welcome done” follow you. Left or right hand and page flow stay per device.
- **Q18. Start the day and Close out.** Each has a switch and a time on the Planner page, and a second switch and time on the Nudges page. The Close out card shows from 5 PM, but its notification comes at 9 PM. My pick: one switch and one time per ritual, on Planner. Nudges keeps an “Also notify me” switch.
- **Q19. “Skip to Today” colour on the welcome.** It’s grey in the prototype and accent in the mock you approved. My pick: accent, as in the mock.
- **Q20. After Delete everything.** Your name is erased and nothing asks for it again. My pick: show only the welcome’s name step.
- **Q21. Stopping a Nebula import.** Once you tap Import there’s no way out, and nothing says why. My pick: no Stop button. Add a line: “This takes a moment. You can undo it after.”
- **Q22. Removing an import later.** Undo works only while the import sheet is open. My pick: a “Remove what came from Nebula” row in Settings › Data, like “Clear sample items”.
- **Q23. Collections row in the import review.** The approved mock has 10 rows. Collections became an 11th, which makes the two columns uneven. My pick: keep it, balance the columns, and update the mock.
- **Q24. Nebula fields with no home in Mira.** Each area’s north star and each person’s check-in rhythm are lost or turned into plain text. Habit notes, milestone notes and routine days are dropped. My pick: bring over north star and check-in rhythm properly, and have the review say what’s left behind.

## Widgets, Watch and Mac

- **Q25. Book progress wording.** The widget spec says “page 142 of 320”. The app says “p. 142 of 320 · about 5h left”. My pick: the app’s wording everywhere.
- **Q26. “Scan page” on the capture widget.** It opens the same photo capture as “Snap”, because Mira has no page scanner. My pick: build a real scan that reads a paper page into your notebook, with a mock first.
- **Q27. Voice capture on the Watch.** Dictation goes straight to the Inbox. The prototype shows a “Mira heard” screen with the parsed items and “File 2 items” / “Say it again”. My pick: build the prototype screen.
- **Q28. Watch capture hint.** The app says “Tap to add by voice” and the prototype says “Hold”. My pick: keep tap, which is how the Watch works.
- **Q29. Undo on the Watch.** A stray tap on a task or habit can’t be taken back. The prototype’s Watch toast has no Undo. My pick: show the toast with an Undo button.
- **Q30. ⌘K on the Mac.** It leaves your page for the Search page. The prototype opens a quick search sheet over the page you’re on. My pick: the prototype’s sheet.
- **Q31. ⌘1 to ⌘4 on the Mac.** The prototype uses Today, Calendar, Vision and Library. The app follows the bar order, so ⌘3 opens Ask Mira. My pick: follow the prototype.
- **Q32. Left or right hand on Mac and iPhone.** The setting does nothing there. My pick: show it on iPad only.
- **Q33. Widgets on the Mac.** The Mac has no widgets. My pick: not for now. Revisit after TestFlight.
