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
  → match (Calendar commit)

## pages/calendar.js (48 actions)

- [x] `cal.view` — closes the sheet  
  → fixed: a day with no page falls back to Agenda instead of an empty Journal (Calendar commit)
- [x] `cal.dayTab`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `cal.weekTab`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `cal.monthTab`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [ ] `cal.phDay`  
  → not yet: phone week strip
- [ ] `cal.aheadAll`  
  → not yet: Ahead timeline (spans, birthdays, events) with a phone cap
- [ ] `cal.dueEarlier`  
  → not yet: Due this month with tasks and an earlier fold
- [ ] `cal.pv` — closes the sheet  
  → not yet: phone-only view sets
- [x] `cal.addTask` — toast: “… · … [undo]” — animates the changed item; ignores if missing: t  
  → fixed: "<title> · tomorrow" with Undo, field keeps focus for the next one (Calendar commit)
- [x] `cal.rename`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `cal.newCal` — toast: “… added [undo]” — ignores if missing: n  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `cal.q`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [x] `cal.mSel`  
  → match (Calendar commit)
- [x] `cal.tray`  
  → match (caps differ slightly; noted) (Calendar commit)
- [x] `cal.openJournal` — navigates  
  → match in part: Page opens the Notebook; see not-yet list (Calendar commit)
- [x] `cal.toNotebook` — toast: “Older pages open in the Notebook on iPad”  
  → match: opens the Notebook (call-out 9) (Calendar commit)
- [x] `cal.task` — toast: “Checked off [undo]” — animates the changed item; ignores if missing: x  
  → kept Done/Not done Undo (call-out 10) (Calendar commit)
- [ ] `cal.mo` — animates the changed item  
  → not yet: "sometime in a month" items need a schema change
- [x] `cal.plan`  
  → fixed wording via move: "<title> · moved to <day>" (Calendar commit)
- [x] `cal.hide`  
  → kept with Undo (house rule) (Calendar commit)
- [x] `cal.ws` — toast: “Weeks start on …”  
  → fixed: "Weeks start on Monday/Sunday" (Calendar commit)
- [ ] `cal.rd`  
  → not yet: weekly reset day
- [ ] `reset.dismiss` — toast: “Reset dismissed for this week [undo]”  
  → not yet: weekly reset card
- [ ] `reset.go`  
  → not yet: weekly reset sheet
- [ ] `reset.finish` — toast: “Weekly reset done. Next week is set.” — closes the sheet  
  → not yet: weekly reset sheet
- [ ] `reset.open` — toast: “… · … [undo]”  
  → not yet: weekly reset sheet
- [ ] `reset.focus`  
  → not yet: weekly reset sheet
- [ ] `reset.pick` — ignores if missing: a  
  → not yet: weekly reset sheet
- [x] `ml.new` — animates the changed item  
  → kept: Mira asks for a name (call-out 6) (Calendar commit)
- [x] `ml.rename` — ignores if missing: l  
  → kept: refuses an empty name, with a shake (call-out 6) (Calendar commit)
- [x] `ml.add` — toast: “Line removed [undo]” — ignores if missing: l  
  → match: Undo kept; the audit's "Line removed" belongs to ml.edit (call-out 19) (Calendar commit)
- [x] `ml.edit`  
  → fixed: an empty line is refused with a red border and a shake (call-out 7) (Calendar commit)
- [x] `ml.del` — toast: “Line removed [undo]” — ignores if missing: l  
  → fixed: "Line removed" with Undo; nothing happens if the line is gone (Calendar commit)
- [x] `ml.anytime` — toast: “… · sent to Anytime [undo]”  
  → fixed: "<line> · sent to Anytime" with Undo, casing kept (Calendar commit)
- [x] `jump.m`  
  → n/a: never triggered in the prototype, or edits device calendars Mira only reads (call-outs 3, 4)
- [ ] `jump.scale`  
  → not yet: scale in the jump sheet
- [ ] `jump.go` — closes the sheet; navigates  
  → not yet: quick chips that jump on tap
- [x] `move.go` — closes the sheet; ignores if missing: x  
  → fixed wording: "<title> · moved to <day>" (Calendar commit)
- [x] `cal.del` — toast: “Deleted … [undo]” — asks to confirm; ignores if missing: g, x  
  → fixed (bug): deleting a repeating item removes only that day ("Removed from this day"); "Delete the whole series" is a separate choice; otherwise "Deleted <title> · in Trash" (Calendar commit)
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

- [ ] `nb.pick`
- [ ] `nb.addInk` — toast: “Nothing new to parse” — animates the changed item; ignores if missing: cur, cv, hd
- [ ] `nb.parse`
- [ ] `nb.undoParse` — toast: “Parse undone”
- [ ] `nb.marks`
- [ ] `nb.tool`
- [ ] `nb.brush`
- [ ] `nb.focusType`
- [ ] `nb.color`
- [ ] `nb.size`
- [ ] `nb.undo` — ignores if missing: k
- [ ] `nb.redo` — ignores if missing: k
- [ ] `nb.lassoDel` — toast: “Deleted … stroke… [undo]”
- [ ] `nb.lassoDone`
- [ ] `nb.flip` — navigates
- [ ] `nb.new` — toast: “New page [undo]” — navigates
- [ ] `nb.type` — ignores if missing: t
- [ ] `nb.voice` — toast: “Heard: remember to water the monstera”
- [ ] `nb.pop`
- [ ] `nb.popClose`
- [ ] `nb.re` — toast: “Changed to  [undo]” — animates the changed item
- [ ] `nb.undoLine` — toast: “Undone. Your ink stays. [undo]”
- [ ] `nb.notTask` — toast: “Kept as a note [undo]” — animates the changed item
- [ ] `nb.paper`
- [ ] `nb.mode`
- [ ] `nb.def` — toast: “Default paper saved” — ignores if missing: cv
- [ ] `nb.toolS`
- [ ] `nb.newS` — closes the sheet
- [ ] `nb.marksS`
- [ ] `nb.review`
- [ ] `nb.pdf` — toast: “PDF of this page is ready to share” — closes the sheet
- [ ] `nb.del` — toast: “d.keep === '0' ? 'Page and its items deleted' : 'Page delete [undo]” — closes the sheet; navigates
- [ ] `pr.toggle`
- [ ] `pr.kind`
- [ ] `pr.w`
- [ ] `pr.p`
- [ ] `pr.file` — closes the sheet
- [ ] `pr.inbox` — closes the sheet; ignores if missing: el, q
- [ ] `nb.parseFrom` — navigates
- [ ] `nb.qclear`
- [ ] `nb.ovm`
- [ ] `nt.by`
- [ ] `nt.edit`
- [ ] `nt.rename` — toast: “Renamed to … [undo]”
- [ ] `nt.mvTopic`
- [ ] `nt.delTopic` — toast: “… deleted [undo]” — asks to confirm
- [ ] `nt.addTopic`
- [ ] `nt.new` — navigates
- [ ] `nt.mode`
- [ ] `nt.pin` — toast: “n.pinned ? 'Pinned to the top of Notes' : 'Unpinned'); });  ”
- [ ] `nt.copy` — toast: “Text copied”
- [ ] `nt.titleEd`
- [ ] `nt.title` — ignores if missing: el, n
- [ ] `nt.setTopic` — toast: “Moved to … [undo]” — closes the sheet
- [ ] `nt.newTopic` — rejects empty/bad input with a shake
- [ ] `nt.del` — toast: “Note deleted [undo]” — asks to confirm; closes the sheet; navigates
- [ ] `nt.modeS` — animates the changed item; ignores if missing: club
- [ ] `cl.fs`
- [ ] `cl.page`
- [ ] `cl.f`
- [ ] `cl.fclear` — animates the changed item; ignores if missing: it
- [ ] `cl.edit`
- [ ] `cl.details` — toast: “Saved [undo]” — rejects empty/bad input with a shake
- [ ] `cl.move` — toast: “Moved to … [undo]” — ignores if missing: to
- [ ] `cl.made` — animates the changed item
- [ ] `cl.finish` — toast: “… · … [undo]” — animates the changed item
- [ ] `cl.status` — toast: “lab(colOf(it.id), d.v), () => { Object.assign(it, was); M.st [undo]” — animates the changed item
- [ ] `cl.remove` — toast: “Removed from … [undo]” — asks to confirm; closes the sheet
- [ ] `cl.rate`
- [ ] `cl.tagEd`
- [ ] `cl.tag`
- [ ] `cl.untag` — rejects empty/bad input with a shake; ignores if missing: D, c, el
- [ ] `cl.sty`
- [ ] `cl.stadd`
- [ ] `cl.strm`
- [ ] `cl.stmv`
- [ ] `cl.saveCol` — toast: “… created [undo]”; “Collection saved [undo]” — closes the sheet; navigates
- [ ] `cl.delCol` — toast: “… deleted [undo]”; “Added to … [undo]” — asks to confirm; animates the changed item; closes the sheet; navigates; ignores if missing: el, q
- [ ] `cl.add`
- [ ] `cl.photo`
- [ ] `pp.tab`
- [ ] `pp.task` — rejects empty/bad input with a shake
- [ ] `pp.save` — toast: “Saved [undo]”; “… added [undo]” — closes the sheet; navigates
- [ ] `pp.del` — toast: “… deleted [undo]” — asks to confirm; closes the sheet; navigates
- [ ] `pp.pick`
- [ ] `pp.import` — toast: “… birthday… added [undo]” — closes the sheet

## pages/system.js (76 actions)

- [ ] `ib.top` — animates the changed item
- [ ] `ib.all`
- [ ] `ib.tab`
- [ ] `ib.accept` — ignores if missing: it
- [ ] `ib.resolve` — ignores if missing: it
- [ ] `ib.delete`
- [ ] `ib.change`
- [ ] `ib.opt` — ignores if missing: e
- [ ] `ib.type`
- [ ] `ib.typed`
- [ ] `ib.acceptAll` — toast: “Filed … [undo]” — animates the changed item
- [ ] `ib.fold` — toast: “Folded … into Unsorted [undo]” — asks to confirm; animates the changed item; ignores if missing: m, old.length, q
- [ ] `ask.q`
- [ ] `ask.send`
- [ ] `ask.tab`
- [ ] `ask.voice` — ignores if missing: i
- [ ] `ask.act` — asks to confirm; animates the changed item
- [ ] `log.undo` — toast: “Undone · … [undo]” — animates the changed item; ignores if missing: l
- [ ] `log.redo` — asks to confirm; ignores if missing: l
- [ ] `cf.tog`
- [ ] `cf.go` — toast: “Moved … to Friday [undo]”; “Reminder added ·  [undo]” — animates the changed item; closes the sheet; ignores if missing: el, list.length
- [ ] `sr.filter`
- [ ] `sr.set` — animates the changed item
- [ ] `sr.clear`
- [ ] `sr.ask` — navigates
- [ ] `sr.handoff` — toast: “m); };   const sysSet = (fn, flash) => { fn(); if (flash) M.” — animates the changed item; navigates; ignores if missing: on.length, sec
- [ ] `set.theme` — toast: “… theme”
- [ ] `set.accent`
- [ ] `set.paperTone`
- [ ] `set.custReset` — toast: “Back to the theme’s colours [undo]” — asks to confirm; ignores if missing: el
- [ ] `tr.restore` — toast: “Restored … [undo]”
- [ ] `tr.all`
- [ ] `tr.empty` — toast: “Emptied … from Trash [undo]” — asks to confirm
- [ ] `set.appear`
- [ ] `set.ai`
- [ ] `set.pro` — ignores if missing: d.moved, drag, h
- [ ] `set.tog`
- [ ] `set.hour` — toast: “p.day ? `… · …` : `… · ${” — ignores if missing: b, pick, scr
- [ ] `pick.time`
- [ ] `pick.day`
- [ ] `set.week`
- [ ] `set.reset`
- [ ] `set.paper`
- [ ] `set.flow`
- [ ] `set.hand`
- [ ] `set.max`
- [ ] `set.kind`
- [ ] `set.travel`
- [ ] `set.loc`
- [ ] `set.contacts` — toast: “Contacts”
- [ ] `set.signout` — toast: “Signed out [undo]”; “Signed back in”
- [ ] `set.export` — toast: “Exported · mira-export-2026-12-17.zip”
- [ ] `set.pdf` — toast: “PDF of Dec 1–17 ready to share”
- [ ] `set.backup`
- [ ] `set.import`
- [ ] `key.prov`
- [ ] `key.save` — toast: “Key saved to your Keychain” — rejects empty/bad input with a shake; closes the sheet
- [ ] `set.notify` — toast: “We’ll tell you once” — asks to confirm; ignores if missing: el
- [ ] `set.delete` — toast: “Everything deleted” — rejects empty/bad input with a shake; closes the sheet
- [ ] `nudge.preview` — toast: “msg, undo); }    [undo]” — navigates; ignores if missing: scr
- [ ] `nudge.do`
- [ ] `ob.next`
- [ ] `ob.back`
- [ ] `ob.sign`
- [ ] `ob.cal`
- [ ] `ob.health`
- [ ] `ob.hand`
- [ ] `ob.imp`
- [ ] `ob.sample`
- [ ] `ob.voice`
- [ ] `ob.photo` — toast: “Read 3 lines from your photo”
- [ ] `ob.finish` — toast: “Welcome, Vera [undo]” — navigates
- [ ] `obw.next`
- [ ] `obw.pick`
- [ ] `obw.done` — toast: “Complications added” — animates the changed item; navigates
- [ ] `wn.do`

## pages/today.js (31 actions)

- [x] `nb.back` — navigates  
  → match (phone segment) (Today commit)
- [x] `today.half` — navigates  
  → match (Today commit)
- [x] `today.planner` — navigates  
  → match (Today commit)
- [x] `today.tab`  
  → match (Today commit)
- [x] `planner.marks`  
  → match (Today commit)
- [x] `planner.page`  
  → match (Today commit)
- [x] `planner.prev` — navigates  
  → match (Today commit)
- [x] `planner.next` — navigates  
  → match (Today commit)
- [x] `notebook.parse` — toast: “Already filed”; “Filed … things”  
  → match: Parse is disabled and reads "Parsed" when nothing is new; the chip says "Filed N · M in Inbox" (Today commit)
- [x] `task.toggle` — toast: “Done [undo]” — animates the changed item; ignores if missing: t  
  → fixed: no toast on iPad/Mac, "Done" with Undo on iPhone, unticking quiet (Today commit)
- [x] `sched.toggle` — toast: “… · done [undo]” — animates the changed item; ignores if missing: x  
  → fixed: "<title> · done" with Undo, unticking quiet (Today commit)
- [x] `session.toggle` — toast: “Walk logged · +… steps [undo]” — animates the changed item; ignores if missing: x  
  → n/a: the walk session is a mock; Health steps are read, not added (Today commit)
- [x] `sched.unfold`  
  → match (Today commit)
- [x] `habit.log` — animates the changed item; ignores if missing: hb  
  → fixed: quiet, the ring is the feedback (Today commit)
- [x] `tracker.water` — toast: “8 glasses. Water done for today.”  
  → fixed: quiet until the goal, then "8 glasses. Water done for today." with Undo (Today commit)
- [x] `tracker.steps` — animates the changed item  
  → kept "Logged" with Undo (call-out 1) (Today commit)
- [x] `tracker.pages` — animates the changed item  
  → kept "Logged" with Undo (call-out 1) (Today commit)
- [x] `tracker.ep`  
  → kept "Logged" with Undo (call-out 1) (Today commit)
- [x] `tracker.mindful`  
  → kept "Logged" with Undo (call-out 1) (Today commit)
- [x] `mood.set` — toast: “Mood logged · ” — animates the changed item; closes the sheet  
  → fixed: "Mood logged · <mood>" with Undo, sheet closes (Today commit)
- [x] `anytime.toggle`  
  → match (Today commit)
- [x] `anytime.toggle1` — animates the changed item  
  → fixed: quiet (Today commit)
- [x] `anytime.today` — toast: “Moved to today [undo]”  
  → fixed: "Moved to today" with Undo (Today commit)
- [x] `task.tomorrow` — toast: “… · moved to Fri [undo]”; “… · moved to Fri [undo]”  
  → fixed: "<title> · moved to tomorrow" with Undo (Today commit)
- [x] `task.letgo` — toast: “Let go of … [undo]”; “Let go of … [undo]”  
  → fixed: "Let go of <title>" with Undo (Today commit)
- [x] `ritual.start` — toast: “Day started”  
  → match: "Day started" (Today commit)
- [x] `ritual.dismissStart` — toast: “Start the day dismissed [undo]”  
  → fixed: "Start the day dismissed" with Undo (Today commit)
- [x] `ritual.close` — toast: “n ? `Day closed · … moved to Fri` : 'Day closed', () => M [undo]”  
  → match: "Day closed · N moved to tomorrow", Undo reopens (Today commit)
- [x] `ritual.reopen`  
  → fixed: quiet (Today commit)
- [ ] `suggest.add` — toast: “Added at  [undo]” — ignores if missing: g  
  → not yet: comes with Plan my day (smarter Mira) (Today commit)
- [ ] `suggest.dismiss` — toast: “Dismissed [undo]”  
  → not yet: comes with Plan my day (smarter Mira) (Today commit)

## pages/watch.js (1 actions)

- [ ] `watch.voice`

## pickers.js (6 actions)

- [ ] `pk.date`
- [ ] `pk.dopen`
- [ ] `pk.month` — rejects empty/bad input with a shake; ignores if missing: el, st
- [ ] `pk.time`
- [ ] `pk.topen` — ignores if missing: st
- [ ] `pk.rep` — ignores if missing: st

## sheets/core-sheets.js (13 actions)

- [ ] `add.kind` — rejects empty/bad input with a shake; ignores if missing: el
- [ ] `add.try`
- [ ] `add.inbox` — toast: “In your Inbox” — rejects empty/bad input with a shake; closes the sheet
- [ ] `add.save` — toast: “Added at 12 PM · tap to set the time [undo]”; “Added to …… [undo]”; “Added to your schedule at … [undo]” — rejects empty/bad input with a shake; closes the sheet; ignores if missing: x
- [ ] `item.tomorrow` — closes the sheet
- [ ] `item.anytime` — toast: “Moved to Anytime [undo]” — animates the changed item; closes the sheet; ignores if missing: r
- [ ] `routine.step` — animates the changed item; ignores if missing: hb
- [ ] `search.set`
- [ ] `search.go` — asks to confirm; navigates
- [ ] `confirm.yes` — asks to confirm; closes the sheet
- [ ] `trash.restore` — toast: “Restored … [undo]” — ignores if missing: r
- [ ] `trash.empty` — toast: “Trash emptied [undo]” — asks to confirm
- [ ] `habit.toggle` — animates the changed item; ignores if missing: el, hb

## sheets/edit-capture.js (19 actions)

- [ ] `edit.kind`
- [ ] `edit.pick`
- [ ] `edit.person`
- [ ] `edit.dl`
- [ ] `edit.subtoggle`
- [ ] `edit.subdel`
- [ ] `edit.subadd` — ignores if missing: t
- [ ] `edit.save` — toast: “Saved [undo]”; “f.seriesChoice === 'one' ? 'Saved for this day' : 'Saved for [undo]”; “where && where !== 'Today' && where !== 'project' && L.list  [undo]” — closes the sheet; ignores if missing: L, f
- [ ] `edit.series`
- [ ] `edit.dup` — toast: “Duplicated [undo]” — closes the sheet; ignores if missing: L
- [ ] `edit.delete` — asks to confirm; ignores if missing: f
- [ ] `edit.delete.do` — toast: “Removed from this day [undo]”; “Deleted … · in Trash [undo]” — ignores if missing: L
- [ ] `voice.again`
- [ ] `voice.stop`
- [ ] `voice.file` — toast: “Filed: 1 task updated, 1 event on Friday [undo]” — closes the sheet
- [ ] `photo.take`
- [ ] `photo.retake`
- [ ] `photo.keep`
- [ ] `photo.file` — toast: “Filed … items from your photo [undo]” — closes the sheet

## shell.js (5 actions)

- [ ] `stage.device`
- [ ] `stage.time`
- [ ] `stage.theme`
- [ ] `stage.reset` — toast: “Mock data reset”
- [ ] `nav.half` — navigates
