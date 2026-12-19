# Behaviour sweep: every action in the prototype

astrid (2026-12-18): "go feature by feature, piece by piece" so the small mistakes the
prototype already avoids don't exist in the app. This file lists every action the
prototype handles (285, pulled from `Design/prototype/js` by script), with what the
prototype does: its toast wording, whether the toast offers Undo, whether it rejects
empty input with a shake, asks to confirm, animates the changed item, closes the sheet,
or quietly does nothing when the thing is gone.

How to check one line:
1. Do it in the prototype (`index.html#d=padL&t=mid&p=/route`), then in Mira on the iPad
   simulator with `-MiraPreviewWorld YES`.
2. Same words, same Undo, same animation, same guard. Then try the states below.
3. Fix any mismatch, tick the box, note the commit.

States to try for every feature, beyond the happy path:
- Connected / not connected / denied (Health, Calendars, Notifications, Location, key).
  Once connected, no "Connect" button anywhere.
- Empty (first launch), one item, many items (500+), very long titles.
- The thing it depends on was deleted, erased or moved (item, collection, page ink).
- Tapped twice fast, done back to back, undone then redone.
- Opened from each device shell (iPad landscape and portrait, iPhone, Mac).
- Light and dark, every accent, larger text.

## core.js (1 actions)

- [x] `nav.back` — ignores if missing: host  
  → match (d3b8c7c)

## pages/calendar.js (48 actions)

- [x] `cal.view` — closes the sheet  
  → fixed: a day with no page falls back to Agenda instead of an empty Journal (d3b8c7c)
- [x] `cal.dayTab`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `cal.weekTab`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `cal.monthTab`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `cal.phDay`    
  → built: phone Week › Blocks shows a 7-day strip with dots and three days of hours from the picked day; UI test testPhoneWeekStripPicksTheDaysShown (fc30598)
- [x] `cal.aheadAll`    
  → built: Year › Ahead is a timeline of deadlines, birthdays and multi-day plans by month; a phone shows 8 then "+N more" (da94b01)
- [ ] `cal.dueEarlier`  
  → not yet: Due this month with tasks and an earlier fold
- [ ] `cal.pv` — closes the sheet  
  → not yet: phone-only view sets
- [x] `cal.addTask` — toast: “… · … [undo]” — animates the changed item; ignores if missing: t  
  → fixed: "<title> · tomorrow" with Undo, field keeps focus for the next one (d3b8c7c)
- [x] `cal.rename`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `cal.newCal` — toast: “… added [undo]” — ignores if missing: n  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `cal.q`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `cal.mSel`  
  → match (d3b8c7c)
- [x] `cal.tray`  
  → match (caps differ slightly; noted) (d3b8c7c)
- [x] `cal.openJournal` — navigates  
  → match in part: Page opens the Notebook; see not-yet list (d3b8c7c)
- [x] `cal.toNotebook` — toast: “Older pages open in the Notebook on iPad”  
  → match: opens the Notebook (call-out 9) (d3b8c7c)
- [x] `cal.task` — toast: “Checked off [undo]” — animates the changed item; ignores if missing: x  
  → kept Done/Not done Undo (call-out 10) (d3b8c7c)
- [ ] `cal.mo` — animates the changed item  
  → not yet: "sometime in a month" items need a schema change
- [x] `cal.plan`  
  → fixed wording via move: "<title> · moved to <day>" (d3b8c7c)
- [x] `cal.hide`  
  → kept with Undo (house rule) (d3b8c7c)
- [x] `cal.ws` — toast: “Weeks start on …”  
  → fixed: "Weeks start on Monday/Sunday" (d3b8c7c)
- [x] `cal.rd`    
  → built: "Weekly reset day" chips in Calendar settings; "Weekly reset on <day>" (a0fc5c8)
- [x] `reset.dismiss` — toast: “Reset dismissed for this week [undo]”    
  → built: × on the card, "Reset dismissed for this week" with Undo (a0fc5c8)
- [x] `reset.go`    
  → built: step dots, Back, Next, Skip this step (a0fc5c8)
- [x] `reset.finish` — toast: “Weekly reset done. Next week is set.” — closes the sheet    
  → built: "Weekly reset done. Next week is set.", closes; the look-back line is kept in Notes (a0fc5c8)
- [x] `reset.open` — toast: “… · … [undo]”    
  → built: Next week / Anytime / Let go, each with its own toast and Undo (a0fc5c8)
- [x] `reset.focus`    
  → built: "<project> · in focus" with Undo (a0fc5c8)
- [x] `reset.pick` — ignores if missing: a    
  → built: + chips move an Anytime item to next week (a0fc5c8)
- [x] `ml.new` — animates the changed item  
  → kept: Mira asks for a name (call-out 6) (d3b8c7c)
- [x] `ml.rename` — ignores if missing: l  
  → kept: refuses an empty name, with a shake (call-out 6) (d3b8c7c)
- [x] `ml.add` — toast: “Line removed [undo]” — ignores if missing: l  
  → match: Undo kept; the audit's "Line removed" belongs to ml.edit (call-out 19) (d3b8c7c)
- [x] `ml.edit`  
  → fixed: an empty line is refused with a red border and a shake (call-out 7) (d3b8c7c)
- [x] `ml.del` — toast: “Line removed [undo]” — ignores if missing: l  
  → fixed: "Line removed" with Undo; nothing happens if the line is gone (d3b8c7c)
- [x] `ml.anytime` — toast: “… · sent to Anytime [undo]”  
  → fixed: "<line> · sent to Anytime" with Undo, casing kept (d3b8c7c)
- [x] `jump.m`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [ ] `jump.scale`  
  → not yet: scale in the jump sheet
- [ ] `jump.go` — closes the sheet; navigates  
  → not yet: quick chips that jump on tap
- [x] `move.go` — closes the sheet; ignores if missing: x  
  → fixed wording: "<title> · moved to <day>" (d3b8c7c)
- [x] `cal.del` — toast: “Deleted … [undo]” — asks to confirm; ignores if missing: g, x  
  → fixed (bug): deleting a repeating item removes only that day ("Removed from this day"); "Delete the whole series" is a separate choice; otherwise "Deleted <title> · in Trash" (d3b8c7c)
- [ ] `span.cal`  
  → not yet: editing multi-day items (Mira only reads them today)
- [ ] `span.save` — toast: “Saved · … – … [undo]” — closes the sheet; ignores if missing: st.value, x  
  → not yet: editing multi-day items
- [x] `move.m`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `move.h`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `move.pick`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `move.th`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `move.tm`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `move.ap`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `move.dur`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)

## pages/library.js (86 actions)

- [x] `nb.pick`  
  → match (Library sweep)
- [x] `nb.addInk` — toast: “Nothing new to parse” — animates the changed item; ignores if missing: cur, cv, hd  
  → match (Library sweep)
- [x] `nb.parse`  
  → match (Library sweep)
- [x] `nb.undoParse` — toast: “Parse undone”  
  → fixed: "Parse undone" (182b8f2)
- [x] `nb.marks`  
  → match (Library sweep)
- [x] `nb.tool`  
  → match (Library sweep)
- [x] `nb.brush`  
  → match (Library sweep)
- [x] `nb.focusType`  
  → match (Library sweep)
- [x] `nb.color`  
  → match (Library sweep)
- [x] `nb.size`  
  → match (Library sweep)
- [ ] `nb.undo` — ignores if missing: k  
  → not yet: disable undo/redo when there is nothing to undo
- [ ] `nb.redo` — ignores if missing: k  
  → not yet: disable undo/redo when there is nothing to redo
- [x] `nb.lassoDel` — toast: “Deleted … stroke… [undo]”  
  → match (Library sweep)
- [x] `nb.lassoDone`  
  → match (Library sweep)
- [x] `nb.flip` — navigates  
  → match (Library sweep)
- [x] `nb.new` — toast: “New page [undo]” — navigates  
  → built: new pages take the default paper (ff7d60d)
- [ ] `nb.type` — ignores if missing: t  
  → not yet: first typed line on an empty page becomes its heading
- [x] `nb.voice` — toast: “Heard: remember to water the monstera”  
  → match (Library sweep)
- [x] `nb.pop`  
  → match (Library sweep)
- [x] `nb.popClose`  
  → match (Library sweep)
- [ ] `nb.re` — toast: “Changed to  [undo]” — animates the changed item  
  → not yet: Inbox and weekend chips in the line pop-over
- [x] `nb.undoLine` — toast: “Undone. Your ink stays. [undo]”  
  → fixed: "Undone. Your ink stays." (182b8f2)
- [x] `nb.notTask` — toast: “Kept as a note [undo]” — animates the changed item  
  → fixed: "Kept as a note" with Undo, pop-over closes (182b8f2)
- [x] `nb.paper`  
  → match (Library sweep)
- [x] `nb.mode`  
  → match (Library sweep)
- [x] `nb.def` — toast: “Default paper saved” — ignores if missing: cv  
  → built: "Use for new pages" in the page's paper menu, "Default paper saved" with Undo (call-out 13) (ff7d60d)
- [x] `nb.toolS`  
  → n/a: never triggered in the prototype (call-out 3)
- [x] `nb.newS` — closes the sheet  
  → match (Library sweep)
- [x] `nb.marksS`  
  → match (Library sweep)
- [x] `nb.review`  
  → built: astrid dropped the first-week review; the review before filing always shows (call-out 14) (ff7d60d)
- [x] `nb.pdf` — toast: “PDF of this page is ready to share” — closes the sheet  
  → match (Library sweep)
- [x] `nb.del` — toast: “d.keep === '0' ? 'Page and its items deleted' : 'Page delete [undo]” — closes the sheet; navigates  
  → fixed: "Page deleted · items kept" or "Page and its items deleted" (182b8f2)
- [x] `pr.toggle`  
  → match (Library sweep)
- [x] `pr.kind`  
  → match (Library sweep)
- [ ] `pr.w`  
  → not yet: When chips per line in the review
- [ ] `pr.p`  
  → not yet: Project chips per line in the review
- [x] `pr.file` — closes the sheet  
  → match (Library sweep)
- [x] `pr.inbox` — closes the sheet; ignores if missing: el, q  
  → match (Library sweep)
- [ ] `nb.parseFrom` — navigates  
  → not yet: parse from the overview should open the page and review
- [x] `nb.qclear`  
  → match (Library sweep)
- [x] `nb.ovm`  
  → n/a: never triggered in the prototype (call-out 3)
- [x] `nt.by`  
  → match (Library sweep)
- [ ] `nt.edit`  
  → not yet: reorder and delete topics
- [x] `nt.rename` — toast: “Renamed to … [undo]”  
  → fixed: "Renamed to <topic>"; the same name just closes the field (182b8f2)
- [ ] `nt.mvTopic`  
  → not yet: topic order needs a schema change
- [x] `nt.delTopic` — toast: “… deleted [undo]” — asks to confirm    
  → built: "Delete topic" beside rename; asks first, notes move to the next topic, "<topic> deleted" with Undo (f52cfa6)
- [ ] `nt.addTopic`  
  → not yet: kept: a topic is made with its first note
- [x] `nt.new` — navigates    
  → built: new notes are "Untitled note" (f52cfa6)
- [x] `nt.mode`  
  → match (Library sweep)
- [x] `nt.pin` — toast: “n.pinned ? 'Pinned to the top of Notes' : 'Unpinned'); });  ”  
  → fixed: "Pinned to the top of Notes" / "Unpinned", Undo kept (call-out 18) (182b8f2)
- [x] `nt.copy` — toast: “Text copied”    
  → built: "Copy text" on the note page, toast "Text copied" (f52cfa6)
- [x] `nt.titleEd`  
  → match (Library sweep)
- [x] `nt.title` — ignores if missing: el, n    
  → built: an emptied title goes back to what it was (f52cfa6)
- [x] `nt.setTopic` — toast: “Moved to … [undo]” — closes the sheet    
  → built: the topic menu moves the note, "Moved to <topic>" with Undo (f52cfa6)
- [x] `nt.newTopic` — rejects empty/bad input with a shake    
  → built: "New topic…" in the topic menu; an empty name shakes (f52cfa6)
- [x] `nt.del` — toast: “Note deleted [undo]” — asks to confirm; closes the sheet; navigates  
  → fixed: deleting the note on show goes back to Notes (182b8f2)
- [x] `nt.modeS` — animates the changed item; ignores if missing: club  
  → match (Library sweep)
- [ ] `cl.fs`  
  → not yet: when and rating filters
- [x] `cl.page`  
  → n/a: never triggered in the prototype (call-out 3)
- [x] `cl.f`  
  → match (Library sweep)
- [x] `cl.fclear` — animates the changed item; ignores if missing: it  
  → match (Library sweep)
- [ ] `cl.edit`  
  → not yet: started and finished date pickers
- [x] `cl.details` — toast: “Saved [undo]” — rejects empty/bad input with a shake  
  → fixed: empty title shakes (182b8f2)
- [x] `cl.move` — toast: “Moved to … [undo]” — ignores if missing: to  
  → fixed: "Moved to <collection>" when only the collection changed (182b8f2)
- [ ] `cl.made` — animates the changed item  
  → not yet: "made N times" for recipes needs a schema change
- [x] `cl.finish` — toast: “… · … [undo]” — animates the changed item  
  → fixed (bug): finishing via tags in the item sheet now records the day it was finished (182b8f2)
- [x] `cl.status` — toast: “lab(colOf(it.id), d.v), () => { Object.assign(it, was); M.st [undo]” — animates the changed item    
  → built: tags (and the status they carry) save at once, "Tagged …" with Undo (fa5c9f3)
- [x] `cl.remove` — toast: “Removed from … [undo]” — asks to confirm; closes the sheet  
  → fixed: "Removed from <collection>" (182b8f2)
- [x] `cl.rate`    
  → built: stars save at once, "Rated N of 5" with Undo (call-out 18) (fa5c9f3)
- [x] `cl.tagEd`  
  → match (Library sweep)
- [x] `cl.tag`    
  → built: a leading # is dropped from tags (207fae2)
- [x] `cl.untag` — rejects empty/bad input with a shake; ignores if missing: D, c, el  
  → match (Library sweep)
- [x] `cl.sty`  
  → match (Library sweep)
- [x] `cl.stadd`  
  → match (Library sweep)
- [x] `cl.strm`  
  → match (Library sweep)
- [x] `cl.stmv`  
  → match (Library sweep)
- [x] `cl.saveCol` — toast: “… created [undo]”; “Collection saved [undo]” — closes the sheet; navigates  
  → fixed: "<name> created" and the new collection opens; edits say "Collection saved" (182b8f2)
- [x] `cl.delCol` — toast: “… deleted [undo]”; “Added to … [undo]” — asks to confirm; animates the changed item; closes the sheet; navigates; ignores if missing: el, q  
  → fixed: "<name> deleted", back to Collections (182b8f2)
- [x] `cl.add`  
  → match: "Added to <collection>" with Undo (182b8f2)
- [x] `cl.photo`  
  → match (Library sweep)
- [ ] `pp.tab`  
  → not yet: events on a person page
- [x] `pp.task` — rejects empty/bad input with a shake  
  → match (Library sweep)
- [x] `pp.save` — toast: “Saved [undo]”; “… added [undo]” — closes the sheet; navigates  
  → fixed: "Add a person" / "Edit <name>", "<name> added" and the person opens, hint "Add a name" (182b8f2)
- [x] `pp.del` — toast: “… deleted [undo]” — asks to confirm; closes the sheet; navigates  
  → fixed: "<name> deleted", back to People (182b8f2)
- [ ] `pp.pick`  
  → not yet: birthdays from Contacts
- [ ] `pp.import` — toast: “… birthday… added [undo]” — closes the sheet  
  → not yet: birthdays from Contacts

## pages/system.js (76 actions)

- [ ] `ib.top` — animates the changed item  
  → not yet: iPhone stack with "next up"
- [ ] `ib.all`  
  → not yet: with ib.top
- [x] `ib.tab`  
  → fixed: "Waiting" with no count when empty (182b8f2)
- [x] `ib.accept` — ignores if missing: it    
  → built: "Filed · task · tomorrow" (what and where), from the drawer too (1a713aa)
- [x] `ib.resolve` — ignores if missing: it    
  → built: an Erased card ("Delete the task too" / "Keep the task"); Merge says "Merged into <item>", Keep both says "Kept both" (1a713aa)
- [x] `ib.delete`  
  → fixed: "Deleted from Inbox", labelled Delete (182b8f2)
- [x] `ib.change`    
  → built: Change opens As / When / Project chips set to Mira's guess; Accept files as set, one Undo; "Pick a day…" for any other day (1a713aa)
- [x] `ib.opt` — ignores if missing: e    
  → built: with ib.change; tap a When or Project chip again to clear it (1a713aa)
- [ ] `ib.type`  
  → not yet: "Type it" copy, focus, and "Yes, that"
- [x] `ib.typed`    
  → built: "Filed “…” to <where>" after typing a line out (1a713aa)
- [x] `ib.acceptAll` — toast: “Filed … [undo]” — animates the changed item  
  → match (System sweep)
- [ ] `ib.fold` — toast: “Folded … into Unsorted [undo]” — asks to confirm; animates the changed item; ignores if missing: m, old.length, q  
  → not yet: astrid to say whether this files or folds (call-out)
- [x] `ask.q`  
  → match (System sweep)
- [x] `ask.send`  
  → match (System sweep)
- [x] `ask.tab`  
  → match (System sweep)
- [x] `ask.voice` — ignores if missing: i  
  → match (System sweep)
- [ ] `ask.act` — asks to confirm; animates the changed item  
  → not yet: per-item choice before Mira acts
- [ ] `log.undo` — toast: “Undone · … [undo]” — animates the changed item; ignores if missing: l  
  → not yet: "Undone · …" with redo
- [ ] `log.redo` — asks to confirm; ignores if missing: l  
  → not yet: Redo in the log
- [ ] `cf.tog`  
  → not yet: with ask.act
- [ ] `cf.go` — toast: “Moved … to Friday [undo]”; “Reminder added ·  [undo]” — animates the changed item; closes the sheet; ignores if missing: el, list.length  
  → not yet: batch move and reminders
- [ ] `sr.filter`  
  → not yet: single-choice filter with counts and groups
- [x] `sr.set` — animates the changed item  
  → fixed: picking a recent search resets the filter (182b8f2)
- [x] `sr.clear`  
  → fixed: clears the filter and puts the cursor back (182b8f2)
- [x] `sr.ask` — navigates  
  → fixed: "Nothing for “…”" with "Ask Mira instead" (182b8f2)
- [x] `sr.handoff` — toast: “m); };   const sysSet = (fn, flash) => { fn(); if (flash) M.” — animates the changed item; navigates; ignores if missing: on.length, sec  
  → n/a: never triggered, automatic in iOS, or by design (⌘K opens Search)
- [x] `set.theme` — toast: “… theme”    
  → built: "<name> theme" with Undo, and " · shows in dark/light" when the other look is on (207fae2)
- [x] `set.accent`  
  → match (System sweep)
- [x] `set.paperTone`  
  → match (System sweep)
- [x] `set.custReset` — toast: “Back to the theme’s colours [undo]” — asks to confirm; ignores if missing: el    
  → built: asks first, "Back to the theme’s colours" with Undo (207fae2)
- [x] `tr.restore` — toast: “Restored … [undo]”  
  → fixed: "Restored <title>" (182b8f2)
- [x] `tr.all`    
  → built: Trash shows 5, then "+N more" (207fae2)
- [x] `tr.empty` — toast: “Emptied … from Trash [undo]” — asks to confirm  
  → fixed: asks first ("Empty the trash?", "N items will be gone for good."), then "Emptied N from Trash" with Undo (182b8f2)
- [ ] `set.appear`  
  → not yet: "Match sunset" or "Match your device": astrid to choose
- [ ] `set.ai`  
  → not yet: Settings › AI with her key (smarter Mira step)
- [x] `set.pro` — ignores if missing: d.moved, drag, h  
  → match (System sweep)
- [ ] `set.tog`  
  → not yet: only the real switches; the rest belong to later features
- [x] `set.hour` — toast: “p.day ? `… · …` : `… · ${” — ignores if missing: b, pick, scr  
  → n/a: never triggered, automatic in iOS, or by design (⌘K opens Search)
- [ ] `pick.time`  
  → not yet: toast after a time setting
- [x] `pick.day`    
  → built: the reset day picker (a0fc5c8)
- [x] `set.week`  
  → match (System sweep)
- [x] `set.reset`    
  → built: Settings › Planner › Your week: Weekly reset switch and day (a0fc5c8)
- [x] `set.paper`  
  → built: Grid paper in Settings and on pages (ff7d60d)
- [x] `set.flow`  
  → match (System sweep)
- [x] `set.hand`  
  → match (System sweep)
- [x] `set.max`    
  → built: 1 to 12, the buttons go quiet at either end (207fae2)
- [ ] `set.kind`  
  → not yet: Phone / Watch / Off per nudge kind
- [ ] `set.travel`  
  → not yet: time zone choice
- [ ] `set.loc`  
  → not yet: location choice
- [ ] `set.contacts` — toast: “Contacts”  
  → not yet: birthdays from Contacts
- [x] `set.signout` — toast: “Signed out [undo]”; “Signed back in”  
  → fixed: "Signed out" (182b8f2)
- [x] `set.export` — toast: “Exported · mira-export-2026-12-17.zip”    
  → built: "Exported · <file name>" (207fae2)
- [ ] `set.pdf` — toast: “PDF of Dec 1–17 ready to share”  
  → not yet: PDF export
- [x] `set.backup`  
  → n/a: never triggered, automatic in iOS, or by design (⌘K opens Search)
- [x] `set.import`  
  → match (System sweep)
- [ ] `key.prov`  
  → not yet: her key sheet (smarter Mira step)
- [ ] `key.save` — toast: “Key saved to your Keychain” — rejects empty/bad input with a shake; closes the sheet  
  → not yet: her key sheet (smarter Mira step)
- [ ] `set.notify` — toast: “We’ll tell you once” — asks to confirm; ignores if missing: el  
  → not yet: no paid tier, per astrid; drop from prototype
- [x] `set.delete` — toast: “Everything deleted” — rejects empty/bad input with a shake; closes the sheet  
  → fixed: "Keep my data", the typed word clears, "Everything deleted" (182b8f2)
- [ ] `nudge.preview` — toast: “msg, undo); }    [undo]” — navigates; ignores if missing: scr  
  → not yet: a live preview
- [ ] `nudge.do`  
  → not yet: toast for Later
- [x] `ob.next`  
  → match (System sweep)
- [x] `ob.back`  
  → match (System sweep)
- [x] `ob.sign`  
  → match (System sweep)
- [x] `ob.cal`  
  → match (System sweep)
- [x] `ob.health`  
  → match (System sweep)
- [x] `ob.hand`  
  → match (System sweep)
- [x] `ob.imp`  
  → match (System sweep)
- [x] `ob.sample`  
  → match (System sweep)
- [ ] `ob.voice`  
  → not yet: "Say it" in onboarding
- [ ] `ob.photo` — toast: “Read 3 lines from your photo”  
  → not yet: "Photo of a list" in onboarding
- [x] `ob.finish` — toast: “Welcome, Vera [undo]” — navigates  
  → fixed: "Welcome, <name>" (182b8f2)
- [x] `obw.next`  
  → n/a: never triggered, automatic in iOS, or by design (⌘K opens Search)
- [x] `obw.pick`  
  → n/a: never triggered, automatic in iOS, or by design (⌘K opens Search)
- [x] `obw.done` — toast: “Complications added” — animates the changed item; navigates  
  → n/a: never triggered, automatic in iOS, or by design (⌘K opens Search)
- [ ] `wn.do`  
  → not yet: Tomorrow on the Watch nudge

## pages/today.js (31 actions)

- [x] `nb.back` — navigates  
  → match (phone segment) (ca12ed3)
- [x] `today.half` — navigates  
  → match (ca12ed3)
- [x] `today.planner` — navigates  
  → match (ca12ed3)
- [x] `today.tab`  
  → match (ca12ed3)
- [x] `planner.marks`  
  → match (ca12ed3)
- [x] `planner.page`  
  → match (ca12ed3)
- [x] `planner.prev` — navigates  
  → match (ca12ed3)
- [x] `planner.next` — navigates  
  → match (ca12ed3)
- [x] `notebook.parse` — toast: “Already filed”; “Filed … things”  
  → match: Parse is disabled and reads "Parsed" when nothing is new; the chip says "Filed N · M in Inbox" (ca12ed3)
- [x] `task.toggle` — toast: “Done [undo]” — animates the changed item; ignores if missing: t  
  → fixed: no toast on iPad/Mac, "Done" with Undo on iPhone, unticking quiet (ca12ed3)
- [x] `sched.toggle` — toast: “… · done [undo]” — animates the changed item; ignores if missing: x  
  → fixed: "<title> · done" with Undo, unticking quiet (ca12ed3)
- [x] `session.toggle` — toast: “Walk logged · +… steps [undo]” — animates the changed item; ignores if missing: x  
  → n/a: the walk session is a mock; Health steps are read, not added (ca12ed3)
- [x] `sched.unfold`  
  → match (ca12ed3)
- [x] `habit.log` — animates the changed item; ignores if missing: hb  
  → fixed: quiet, the ring is the feedback (ca12ed3)
- [x] `tracker.water` — toast: “8 glasses. Water done for today.”  
  → fixed: quiet until the goal, then "8 glasses. Water done for today." with Undo (ca12ed3)
- [x] `tracker.steps` — animates the changed item  
  → kept "Logged" with Undo (call-out 1) (ca12ed3)
- [x] `tracker.pages` — animates the changed item  
  → kept "Logged" with Undo (call-out 1) (ca12ed3)
- [x] `tracker.ep`  
  → kept "Logged" with Undo (call-out 1) (ca12ed3)
- [x] `tracker.mindful`  
  → kept "Logged" with Undo (call-out 1) (ca12ed3)
- [x] `mood.set` — toast: “Mood logged · ” — animates the changed item; closes the sheet  
  → fixed: "Mood logged · <mood>" with Undo, sheet closes (ca12ed3)
- [x] `anytime.toggle`  
  → match (ca12ed3)
- [x] `anytime.toggle1` — animates the changed item  
  → fixed: quiet (ca12ed3)
- [x] `anytime.today` — toast: “Moved to today [undo]”  
  → fixed: "Moved to today" with Undo (ca12ed3)
- [x] `task.tomorrow` — toast: “… · moved to Fri [undo]”; “… · moved to Fri [undo]”  
  → fixed: "<title> · moved to tomorrow" with Undo (ca12ed3)
- [x] `task.letgo` — toast: “Let go of … [undo]”; “Let go of … [undo]”  
  → fixed: "Let go of <title>" with Undo (ca12ed3)
- [x] `ritual.start` — toast: “Day started”  
  → match: "Day started" (ca12ed3)
- [x] `ritual.dismissStart` — toast: “Start the day dismissed [undo]”  
  → fixed: "Start the day dismissed" with Undo (ca12ed3)
- [x] `ritual.close` — toast: “n ? `Day closed · … moved to Fri` : 'Day closed', () => M [undo]”  
  → match: "Day closed · N moved to tomorrow", Undo reopens (ca12ed3)
- [x] `ritual.reopen`  
  → fixed: quiet (ca12ed3)
- [ ] `suggest.add` — toast: “Added at  [undo]” — ignores if missing: g  
  → not yet: comes with Plan my day (smarter Mira) (ca12ed3)
- [ ] `suggest.dismiss` — toast: “Dismissed [undo]”  
  → not yet: comes with Plan my day (smarter Mira) (ca12ed3)

## pages/watch.js (1 actions)

- [ ] `watch.voice`  
  → not yet: Watch voice should parse like the phone, not only go to Inbox

## pickers.js (6 actions)

- [x] `pk.date`  
  → match in part (see not-yet) (182b8f2)
- [x] `pk.dopen`  
  → match (System sweep)
- [x] `pk.month` — rejects empty/bad input with a shake; ignores if missing: el, st  
  → match (System sweep)
- [x] `pk.time`  
  → by design: Apple's time wheel (Dec 18) (182b8f2)
- [x] `pk.topen` — ignores if missing: st    
  → built: "Pick a time…" (207fae2)
- [x] `pk.rep` — ignores if missing: st  
  → match (label "Daily") (182b8f2)

## sheets/core-sheets.js (13 actions)

- [x] `add.kind` — rejects empty/bad input with a shake; ignores if missing: el  
  → match (System sweep)
- [x] `add.try`  
  → match (System sweep)
- [x] `add.inbox` — toast: “In your Inbox” — rejects empty/bad input with a shake; closes the sheet  
  → match (System sweep)
- [ ] `add.save` — toast: “Added at 12 PM · tap to set the time [undo]”; “Added to …… [undo]”; “Added to your schedule at … [undo]” — rejects empty/bad input with a shake; closes the sheet; ignores if missing: x  
  → not yet: Habit and Project open their editors
- [x] `item.tomorrow` — closes the sheet  
  → match (System sweep)
- [x] `item.anytime` — toast: “Moved to Anytime [undo]” — animates the changed item; closes the sheet; ignores if missing: r  
  → match (System sweep)
- [x] `routine.step` — animates the changed item; ignores if missing: hb  
  → fixed: quiet (182b8f2)
- [x] `search.set`  
  → n/a: never triggered, automatic in iOS, or by design (⌘K opens Search)
- [x] `search.go` — asks to confirm; navigates  
  → n/a: never triggered, automatic in iOS, or by design (⌘K opens Search)
- [x] `confirm.yes` — asks to confirm; closes the sheet  
  → match (System sweep)
- [x] `trash.restore` — toast: “Restored … [undo]” — ignores if missing: r  
  → fixed: "Restored <title>" (182b8f2)
- [x] `trash.empty` — toast: “Trash emptied [undo]” — asks to confirm  
  → fixed: as tr.empty (182b8f2)
- [x] `habit.toggle` — animates the changed item; ignores if missing: el, hb  
  → fixed: quiet, "Log it" ↔ "Undo today" (182b8f2)

## sheets/edit-capture.js (19 actions)

- [x] `edit.kind`    
  → built: picking Event with no day or time sets today at 9 AM (207fae2)
- [x] `edit.pick`  
  → match (System sweep)
- [x] `edit.person`  
  → match (System sweep)
- [ ] `edit.dl`  
  → not yet: soft target / hard deadline
- [x] `edit.subtoggle`  
  → match (System sweep)
- [x] `edit.subdel`  
  → match (System sweep)
- [x] `edit.subadd` — ignores if missing: t  
  → match (System sweep)
- [x] `edit.save` — toast: “Saved [undo]”; “f.seriesChoice === 'one' ? 'Saved for this day' : 'Saved for [undo]”; “where && where !== 'Today' && where !== 'project' && L.list  [undo]” — closes the sheet; ignores if missing: L, f  
  → fixed in part: "Add a title" with a shake (182b8f2)
- [x] `edit.series`    
  → built: "Change “<title>”" with the day under it (207fae2)
- [x] `edit.dup` — toast: “Duplicated [undo]” — closes the sheet; ignores if missing: L    
  → built: Duplicate in the editor makes an open "(copy)" beside it, "Duplicated" with Undo, closes (207fae2)
- [x] `edit.delete` — asks to confirm; ignores if missing: f  
  → match (System sweep)
- [x] `edit.delete.do` — toast: “Removed from this day [undo]”; “Deleted … · in Trash [undo]” — ignores if missing: L  
  → fixed (bug): one day of a repeat, "Removed from this day"; otherwise "Deleted <title> · in Trash" (182b8f2)
- [x] `voice.again`  
  → match (System sweep)
- [x] `voice.stop`  
  → match (System sweep)
- [ ] `voice.file` — toast: “Filed: 1 task updated, 1 event on Friday [undo]” — closes the sheet  
  → not yet: fallback words when nothing filed
- [x] `photo.take`  
  → match (System sweep)
- [x] `photo.retake`  
  → match (System sweep)
- [x] `photo.keep`  
  → match (System sweep)
- [x] `photo.file` — toast: “Filed … items from your photo [undo]” — closes the sheet  
  → match (System sweep)

## shell.js (5 actions)

- [x] `stage.device`  
  → n/a: prototype stage controls
- [x] `stage.time`  
  → n/a: prototype stage controls
- [x] `stage.theme`  
  → n/a: prototype stage controls
- [x] `stage.reset` — toast: “Mock data reset”  
  → n/a: prototype stage controls
- [x] `nav.half` — navigates  
  → n/a: prototype stage controls
