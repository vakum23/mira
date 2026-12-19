# Library: designer review (visual consistency)

Code: Packages/MiraKit/Sources/MiraFeatures/Library/*. Paths below are relative to
Packages/MiraKit/Sources/ unless they start with Design/. Shots: /mnt/project-files/prototype-audit/shots.
Not repeated here: PageThumbnail in dark mode (already in notebook-designer.md #1).

1. [High] The same book or film is drawn by four different cover renderers depending on the screen
   Where: MiraFeatures/Library/Covers.swift:70 (`CoverFront`, CoverMat palette, used on the collection list and page); MiraDesign/CoverArt.swift:6 (`CoverArt`, a different gradient palette, used by Today's tile at MiraFeatures/Today/TrackerFlow.swift:729-731); MiraFeatures/Library/CollectionsAndPeople.swift:11-45 (`CoverView`, a grey paper2 box with the title in caption type, used by the item sheet at :309 and Today at TrackerFlow.swift:727 and TrackersGrid.swift:268); MiraFeatures/Library/CollectionSheets.swift:586-605 (`RemoteCover`, a grey box with 7 pt Inter title, used by the add and pick sheets, e.g. TrackerFlow.swift:616, TrackerBuilder.swift:447). The real Open Library/TMDB cover is also used unevenly: the collection page lays it over the designed cover (CollectionsAndPeople.swift:213), but the collection list's posters, boxes, records and the face-out book never show it (Covers.swift:329, 348, 375, 546). Prototype: Design/prototype/js/pages/library.js:885-887 ("every cover in the app (Today's reading and watching cards included) uses the same press"; `X.bigCover` for the item sheet).
   Now: The Salt Orchard has a cream-and-green CoverMat cover on the shelf and in the grid. On Today's Reading tile it has a green CoverArt gradient. In its own item sheet it's a grey box with its title. In Find/Add it's a tiny grey box. A film with a TMDB poster shows the poster on the collection page but a drawn poster on the Collections list.
   Should: one cover view everywhere: the real cover when there is one, otherwise `CoverFront` in the item's collection style. The item sheet shows it big in its collection style (recipe card, stamp or front), as `X.bigCover` does. Source: prototype library.js:885-887; rule against styling the same thing two ways.
   Tag: FIX
   Not done: one shared cover view is a larger refactor of four renderers; left for a later pass

2. [High] On iPhone, Collections is a single column of full-size widgets. The prototype uses two-up mini tiles
   Where: MiraFeatures/Library/CollectionsAndPeople.swift:65 (`cols = 1` when compact), :79-105 (the same header-row widget with "+" and "Open" on every device); MiraFeatures/Library/LibraryView.swift:145 ("New collection" on every device). Prototype: library.js `tile()` and `collectionsPage` (`ctx.isPhone` → `.cl-tiles`, "New"); shot phone-mid-_library_collections.png.
   Now: on iPhone each collection is a full-width card. The title, + and Open sit on top, so seven collections take several screens.
   Should: on iPhone, a 2-column grid of compact tiles. Each tile has the mini stage (up to 6 spines, 2 posters/boxes/cards/stamps, 1 record), the name in italic serif under it, then the "● Reading The Salt Orch…" line. The whole tile opens the collection, with no + or Open. The header button reads "New". Source: prototype phone layout.
   Tag: FIX
   Done: ✓ 2195ab5

3. [High] People in dark mode: avatars, birthday cards and the person header keep light-paper colours
   Where: MiraFeatures/Library/CollectionsAndPeople.swift:499 (`PersonAvatar` radial gradient #FBF6EC→#EDE3D2 with a `MiraTheme.sub` initial), :457 (first birthday card gradient from #FFF6E6), :632 (person header gradient to #FBF3E4), :513 (DateBadge band #4A3F37).
   Now: in any dark theme every avatar is a bright cream disc, and the initial uses the dark theme's light `sub`, so it is light on cream and hard to read. The person header fades from the dark card to bright cream across its width. The first birthday card starts bright cream behind light text.
   Should: these come from MiraTheme tokens with dark values, such as a warm-card token for the header and birthday glow and paper2/card for the avatar. Source: rule "Views use MiraTheme colours and fonts only"; dark mode check.
   Tag: FIX
   Done: ✓ 31e8ff9

4. [Medium] Library's "Now" strip is always green, while Today shows the same item in its own type's colour. It also drops "10 pages today"
   Where: MiraFeatures/Library/CollectionsAndPeople.swift:261, 275, 282 (`#4FA87E` hard-coded for the kicker, bar and button), compared with MiraFeatures/Today/TrackerFlow.swift:715 (`ThingTile` colour: green for books/manga, #5E7FD0 for games, #C2577A for shows/films). Prototype: library.js collectionPage uses `U.tracker('reading'|'watching')` (the Today tile itself); shot phone-mid-_library_collection-idbooks.png shows "10 pages today" on the right of the strip.
   Now: Harbor Lights is pink on Today and green on the Shows page. Lanternfall is blue on Today and green on Games. The strip has no "what you did today" line, but the Today tile does (`lastTime`).
   Should: the strip takes the colour from the same rule as the Today tile (one shared helper, through MiraTheme), and shows the same "10 pages today" line. Source: prototype (the strip *is* the Today tracker); "same item shown the same way".
   Tag: FIX
   Done: ✓ 31e8ff9

5. [Medium] Dark mode on Collections and Notes differs from the prototype's dark rules
   Where: MiraFeatures/Library/Covers.swift:560 (shelf board always #E4D5B8→#D3BF99) and :556 (bookend); MiraFeatures/Library/LibraryView.swift:621-624 (`RuledNoteCard`: `cardWarm` with fixed #EDE3D2 rules), :812 (NotePage paper is `cardWarm`, which turns dark). Prototype: Design/prototype/css/pages/library.css:806 (dark `.cl-board` #5A4D3C→#463B2E), :809 (dark `.nt-card` #2C2824), :800 (dark `.nt-paper` stays a lit sheet #F3EBDD).
   Now: in dark mode the shelf board is a bright beige plank on a dark card. Pinned note cards are dark but have bright beige rules across them. The note page turns dark, though the prototype keeps it a lit sheet.
   Should: follow library.css:800-809. The board goes dark, the note-card rules use a dark-aware line colour, and the note page stays lit with navy/ink text (same approach as the notebook fix). Source: prototype dark CSS.
   Tag: FIX
   Done: ✓ 31e8ff9

6. [Medium] "Birthdays coming up" cards differ from the prototype: ring, highlight and count
   Where: MiraFeatures/Library/CollectionsAndPeople.swift:414 (`prefix(compact ? 2 : 4)`), :423 (2 columns when compact), :444/:500 (ring only on the first card, a full static circle), :448/:457 (amber text and glow for the *first* card, not for soon ones). Prototype: library.js:1121 (`bd.slice(0, isPhone ? 3 : 5)`, an arc ring on every card filled `1 - days/120`, `soon` = within 30 days); shot phone-mid-_library_people.png.
   Now: iPhone shows 2 cards in a 2-up grid and iPad shows 4. Only the first card has a ring, and it is always a full circle. A birthday 100 days away still gets the amber "first" treatment if it's the nearest one.
   Should: 3 cards in a row on iPhone and 5 elsewhere. Every avatar gets a progress arc showing how close the birthday is. Amber text and the warm glow mark birthdays within 30 days, matching DateBadge's `hot` rule at :477. Source: prototype.
   Tag: FIX
   Done: ✓ 31e8ff9

7. [Medium] On iPhone, a person's page stacks every card instead of using Tasks · Notes · Pages tabs
   Where: MiraFeatures/Library/CollectionsAndPeople.swift:634-643 (narrow width: tasks, notes, then "In your notebook" stacked), :714 (title "In your notebook"). Prototype: shot phone-mid-_library_person-idzoya.png (italic section tabs Tasks · Notes · Pages under the header card, one card at a time); mac-mid-_library_person-idzoya.png for the wide two-column layout, which Swift matches.
   Now: on iPhone you scroll through all three cards. The prototype's "Pages" section is not offered as a tab.
   Should: on compact width, show the header card, then SectionTabs-style italic tabs (Tasks · Notes · Pages) with one card shown. The wide layout stays as it is. Source: prototype phone shot.
   Tag: FIX
   Done: ✓ f0a45d2

8. [Medium] A note's topic is picked with a system Menu and reads "Topic None"
   Where: MiraFeatures/Library/LibraryView.swift:737-751 (`Menu` in a hand-made capsule; `note.topic ?? "None"`). Compare MiraFeatures/Library/CollectionsAndPeople.swift:147 and :354 (the tag filter and "Move to" use the shared `MiraDropdown`, Dec 19).
   Now: topics are a list that grows, but here they open a system menu with its own look. A note without a topic shows the word "None".
   Should: use `MiraDropdown` like the other growing lists in Library, with a plain "No topic" none label, or show nothing after "Topic". Source: rules "a list that can grow uses a dropdown", "no system select controls", "show nothing for an empty field"; consistency with Library's other dropdowns.
   Tag: FIX
   Done: ✓ 31e8ff9

9. [Medium] Note text is set in Inter, though the prototype uses her hand on cards and serif on the page
   Where: MiraFeatures/Library/LibraryView.swift:568 (NoteRow first line, Inter 13.5 sub; the doc comment at :559 says "a line of her hand"), :608 (RuledNoteCard lines, Inter), :821 (NotePage editor, Inter 17). Prototype: library.css:230 (`.nt-hand` 20 px Caveat #2E3A5A), :244 (`.nt-rh` hand), :270 (`.nt-ta` text editor, serif 17 px / 1.7); library.js:1130 (person page notes row in hand).
   Now: note previews and the note page are in Inter, unlike the notebook rows and "In your notebook" lines next to them, which use her hand.
   Should: since notes are now text only, astrid should decide whether previews keep the hand look. At minimum the editor should use serif 17 with 1.7 line height, as the prototype's text mode does. Source: prototype; approved model "Library notes are text only".
   Tag: ASK-ASTRID (hand on previews); FIX (serif editor)
   Done: ✓ 31e8ff9 (serif editor). Hand on previews: Held for astrid

10. [Low] Stars are drawn two ways, and one of them uses the system font
    Where: MiraFeatures/Library/CollectionsAndPeople.swift:235 (grid: "★" text in `.system(size: 10)`, coloured `accent`/`line`), :328 (item sheet: SF Symbols `star` / `star.fill`, outline style). Prototype: library.js:790 (`stars()`: the same ★ glyph for both the grid and the big sheet stars).
    Now: the grid shows filled glyph stars, and the sheet shows SF outline stars with a different shape and weight.
    Should: one shared star view in MiraTheme fonts (or a LineIcon), used in both places. Source: rule "MiraTheme colours and fonts only"; prototype.
    Tag: FIX
    Done: ✓ f0a45d2

11. [Low] Pinned note cards lose their brass pin and slight tilt
    Where: MiraFeatures/Library/LibraryView.swift:631 (faint `LineIcon(.pin)`), :603-634 (no rotation). Prototype: library.css:226 (`--tilt` ±0.6°, which straightens on hover) and :233 (`.nt-pin`, a brass pushpin ball); library.js:663.
    Now: the cards sit flat with a faint outline pin icon.
    Should: a small brass pin (MiraTheme accent gradient) and the ±0.6° tilt that straightens on press. Source: prototype.
    Tag: FIX
    Done: ✓ 31e8ff9
# Library: UI expert review (interaction and states)

Lens: buttons, sheet flows, shared pickers, states (no network, no results, no key, empty), deleting with
undo, add flows, the chips-or-dropdown rule, rotation, Dynamic Type and VoiceOver. I also compared how
Library and Today's trackers handle the same action. Paths are under `Packages/MiraKit/Sources/`.
I checked every finding in the source. Ticked items in `Design/audit/*` and findings already in today-ui.md
and notebook-ui.md are not repeated.

1. [High] Deleting a collection never asks about its trackers, and its tracked items stay on Today
   Where: MiraFeatures/Library/CollectionsAndPeople.swift:168, 174-178 (ConfirmSheet "Its items go with it." → `delete(collection)`); MiraDomain/LibraryCommands.swift:301-308 (only sets `collection.deletedAt`); MiraDomain/LibraryCommands.swift:26-28 (`collectionItem(id:)` checks only the item's own `deletedAt`), which `item(of:)` uses at TrackerCommands.swift:42-44.
   Now: removing one item asks "This is on your Reading tracker. Remove it there too?" (CollectionsAndPeople.swift:361-362 → TrackerFlow.swift:1071). Deleting the whole Books collection asks nothing. Its items are never marked deleted, so the Reading tile on Today keeps following a book that is now in Trash. It keeps logging pages, offers "Mark as finished?", and moves tags on a collection she can't see.
   Should: the rule for this feature is "deleting an item from a collection asks whether to remove it from its tracker too". Deleting a collection deletes every item in it, so the same question applies. If any item is followed, the confirm should name the trackers and offer "Keep them on the trackers" or "Remove from both", as RemoveTrackedSheet does. The Undo must put back both the collection and the trackers.
   Tag: FIX
   Done: ✓ 31e8ff9

2. [High] The collection's "+10 pages" logs differently from the same button on Today
   Where: CollectionsAndPeople.swift:279-283 (`$0.log(t, on: today, value: step)`) compared with Today/TrackersGrid.swift:314-316 (`logThing(t, amount:on:)`). MiraDomain/TrackerCommands.swift:183-201 (`logThing` adds the start tag, refreshes the tracker's copy and works out `askToFinish`).
   Now: "+10 pages", "+1 chapter", "Watched one" and "Played today" on the collection's Now strip use the plain `log`. The start tag is not added, the tracker's copy is not refreshed, and the strip never shows "Mark as finished?". On the last page it keeps offering "+10 pages", while Today's tile for the same book has already switched to FinishAsk (TrackerTiles.swift:213-236).
   Should: the strip's comment says "the same numbers and words as the tile on Today" (CollectionsAndPeople.swift:264-266), so it should behave the same way too. Call `logThing`, and show FinishAsk in place of the step button when `asksToFinish` is true.
   Tag: FIX
   Done: ✓ 31e8ff9

3. [High] Adding to a collection: no network shows "Nothing found", and the toast repeats on every pause
   Where: Library/CollectionSheets.swift:427-439 (on `r.failed` it shows a toast, then sets `matches = []` and `searched = true`), :399-401 ("Nothing found on \(source.label). Add it as your own instead."), :382-387 (a new search after each 450 ms pause).
   Now: with no network, every pause in typing raises another "can't reach" toast. Under the field the sheet also says "Nothing found on Open Library", which is wrong because nothing was searched. Today's find sheet handles the same failure with a toast only (Today/TrackerFlow.swift:652-655), so the two search sheets disagree.
   Should: one offline state, shown once in the sheet (for example "Can't reach Open Library right now. Add it as your own."), with no "Nothing found" line and no repeated toasts. Use the same state in ThingFindSheet. behaviours.md lists offline as a state every place must handle.
   Tag: FIX
   Done: ✓ ec96ef0

4. [Medium] Library's add search doesn't show what she already has; Today's find marks it "yours"
   Where: CollectionSheets.swift:390-420 (shows only catalogue results, and Add always makes a new item); compare Today/TrackerFlow.swift:520-529, 613-633 ("In your Books" first, each marked "yours").
   Now: searching "Salt Orchard" in Add to Books lists the catalogue copy with an Add button, even though the book is already on the shelf. One tap makes a duplicate. Picking the same book from Today's tracker flow shows her own copy first, with the "yours" badge.
   Should: one search behaviour. Show her own matching items first with the "yours" badge (tapping one opens its item sheet), then the catalogue. A catalogue row she already has should say so in place of Add, or open her copy. Source: Today's ThingFindSheet ("Your own things come first").
   Tag: FIX
   Done: ✓ ec96ef0

5. [Medium] The no-key state is explained in one sheet and silent in the two that search
   Where: CollectionSheets.swift:268-277 (New/Edit collection: "Searching shows and films needs a TMDB key, so for now you add each one with a photo or a link."); :343, 348-353 (Add to a shows collection with no key: just the photo-and-link form, with no word on why there is no search); Today/TrackerFlow.swift:650 (`guard … canSearch(source) else { return }`: nothing happens, with no message).
   Now: someone adding to Films, or finding a show for a tracker, gets a sheet where search is missing or does nothing, with no reason given.
   Should: say it in each place, in plain words (no "TMDB key"), and put it in the sheet itself, as the collection sheet does. Ideally it links to the Settings row that turns search on. Source: brief lens "no key", and "no button does nothing".
   Tag: FIX
   Done: ✓ ec96ef0

6. [Medium] After an item is added, its sheet doesn't open, and "Add your own" loses what she typed
   Where: CollectionSheets.swift:441-461 (`add` dismisses the sheet); :356, 365 + :479-484 (Add your own opens OwnItemSheet with an empty name). Prototype library.js:1088-1090 (`addItem`: "add, then ask the status on the item itself", opens `collection-item`, toast "Added to Books" with Undo).
   Now: Add closes everything, so tagging the new book as Reading is a second trip. If she types "my grandmother's teapot", finds nothing and taps "Add your own", a second sheet opens over the first and she has to type the name again. Today's find offers `Use "<query>"` in one tap (TrackerFlow.swift:557-559).
   Should: after Add, open the new item's ItemSheet, as the prototype does. Carry the query into "Add your own" as the name.
   Tag: FIX
   Done: ✓ ec96ef0

7. [Medium] Typed changes in the item sheet are lost when the sheet is swiped away, and its parts save in different ways
   Where: CollectionsAndPeople.swift:295-400. Rating (:322-326) and tags (:339-342) save at once with Undo. Title, By, Note and Move to save only on Save (:365, :390-399). There is no Cancel or ✕, and no `miraSheet`. Compare NotePage, which saves as you type (LibraryView.swift:836-840), and prototype library.js:964, 990 (the item note saves on input).
   Now: she types a note on a book and swipes the sheet down, as she can with every other Library sheet. The note is gone, with no warning. Stars and tags from the same visit were kept. The sheet also has no ✕, unlike CollectionEditSheet and AddItemSheet (CollectionSheets.swift:248, 363).
   Should: save the note as she types, as Notes and the prototype do. Save title and By when the field loses focus, or ask before throwing them away. Give the sheet the shared `miraSheet` and ✕ like the other Library sheets.
   Tag: FIX
   Done: ✓ ec96ef0

8. [Medium] Library has no single "finished" action; Today asks "Mark as finished?"
   Where: CollectionsAndPeople.swift:336-342 (in the item sheet, finishing means picking the finish tag from the "Add a tag" dropdown); prototype library.js:966, 973-976 (item sheet's primary button `K.act`, e.g. "Read it", with the finished stamp); Today: TrackerTiles.swift:213-236 (FinishAsk) and TrackerFlow.swift:899, 910-912 ("I finished it" → ConfirmSheet "Mark as finished?").
   Now: on Today, finishing a book is one clear question. In the Library it is a tag hidden among the other tags in a dropdown, with no confirmation and no stamp.
   Should: offer one action in the item sheet, named after the collection's finish tag (for example "Completed ✓"), and make it behave like FinishAsk. Today's tile then stops asking. This brings back a prototype button under the new tags model, so astrid should see it first.
   Tag: ASK-ASTRID
   Held for astrid

9. [Medium] Notes: Delete asks first on the note page but not from the list
   Where: LibraryView.swift:503-506 (topic-card context menu "Delete", runs at once) and :635-637 (pinned card context menu, runs at once); compare :722-725 (note page: ConfirmSheet "Delete …? It stays in Trash until you empty it."). Prototype library.js:735-740 (`nt.del` always confirms, then "Note deleted" with Undo).
   Now: the same note is deleted two different ways depending on where she is.
   Should: one rule. Either confirm everywhere (prototype) or nowhere and rely on Undo. Pick one and use it for notes, collection items and people in the Library.
   Tag: FIX
   Done: ✓ 31e8ff9

10. [Medium] Note topic uses a system Menu
    Where: LibraryView.swift:736-751 (`Menu { ForEach(topics) … "New topic…" }`), plus a separate inline "New topic" field (:769-786).
    Now: topics are hers and grow with use. The picker is a system pop-up menu, while the item sheet's "Move to" and the tag filter use MiraDropdown (CollectionsAndPeople.swift:147, 354).
    Should: MiraDropdown with "New topic…", as ItemTagPicker does (CollectionSheets.swift:166-168). Rules: "a list that can grow uses a dropdown" and "no system select controls; use the shared pickers".
    Tag: FIX
    Done: ✓ 31e8ff9

11. [Medium] Links that look tappable but do nothing
    Where: LibraryView.swift:86 (`openProject: { _ in }`), :844-865 (the note's Project and Person links are plain rows); CollectionsAndPeople.swift:619-622 (person page project chips are `Text`). Prototype library.js:697-698 (`nt-link` buttons go to the project and the person), :1127 (person hero chips go to `/vision/project`).
    Now: the note page's LINKS card and the person page's project chips look like the prototype's buttons, but nothing happens when tapped. VoiceOver reads them as plain text.
    Should: open the project in Vision and the person in People. `session.opening` already handles `.person`. Rule: "no button does nothing".
    Tag: FIX
    Done: ✓ 31e8ff9, f0a45d2

12. [Medium] Library sheets put their buttons in five different orders
    Where: CollectionEditSheet CollectionSheets.swift:240-248 (Create | Cancel on the left, plus ✕); OwnItemForm :522-526 (Add | Cancel); AddItemSheet :355-360 (Add your own … Cancel link, plus ✕); PersonEditSheet CollectionsAndPeople.swift:545-549 (Cancel on the left … Save on the right, title in `Fonts.title`, no `miraSheet`); ItemSheet :360-366 (Remove on the left … Save on the right, no Cancel); RemoveTrackedSheet Today/TrackerFlow.swift:1081-1094 (Cancel link on the left … two actions); shared ConfirmSheet MiraDesign/Toast.swift:165-182 (… Cancel | Confirm on the right).
    Now: Save sits on the left in one sheet and the right in the next. Cancel can be first, last or missing.
    Should: one order. The prototype's `.sheet-acts` is primary, then Cancel, with the danger action pushed to the far end (library.js:966, 1012, 1162). Use the shared `miraSheet` and `sheetTitle` in every sheet. On Mac, ItemSheet and PersonEditSheet have no `miraSheet` width.
    Tag: FIX
    Done: ✓ ec96ef0

13. [Medium] "Remove it there too?" doesn't fit on iPhone or with large text
    Where: Today/TrackerFlow.swift:1081-1096 (Cancel + "Keep it on the tracker" + "Remove from both" in one HStack, `.miraDetents([.height(220)])`); the same fixed 220 pt in ConfirmSheet, Toast.swift:186, which collection, item, note and person delete all use.
    Now: on a 390 pt iPhone the three pills need about 380 pt inside 342 pt, so labels squeeze or wrap. With larger text (Inter and Fraunces scale with Dynamic Type, Theme.swift:81-86), a title plus a body line plus the buttons overflows the fixed 220 pt sheet. This is the sheet the rule for this feature depends on.
    Should: stack the choices vertically when space is short (ViewThatFits). Size the sheet to its content instead of a fixed height. Source: brief ("check iPhone … and large text").
    Tag: FIX
    Done: ✓ 31e8ff9

14. [Medium] Turning the iPad while typing a note drops the keyboard
    Where: LibraryView.swift:690, 700-711 (`wide = width >= 860` switches between HStack and VStack branches, so `toolbar`, `newTopicRow` and the `paper` TextEditor get new identities).
    Now: in landscape the note area is about 1138 pt (wide). In portrait it is about 778 pt (narrow). Rotating mid-sentence rebuilds the editor, so focus and the cursor are lost and the keyboard closes. The text survives because it lives in NotePage state. Split View does the same.
    Should: keep the editor's identity across both layouts (one container whose axis changes, or a `matchedGeometryEffect`/`id`). Source: brief ("iPad portrait AND landscape"), the same class of problem as today-ui #1.
    Tag: FIX
    Done: ✓ 31e8ff9

15. [Low] Smaller states: large text, VoiceOver, long lists and look-alike controls
    Where and what:
    - Fixed heights clip at larger text: RuledNoteCard lines `.frame(height: 30)` and `.frame(height: 23)` (LibraryView.swift:606, 608); DateBadge is 32×34 with a scaling `serif(17)` (CollectionsAndPeople.swift:514-516).
    - VoiceOver reads "1 stars" (CollectionsAndPeople.swift:237, 333; the same problem as the fixed "1 books"). The star buttons don't say which one is on. Stamp and recipe cells read decorative text such as the stamp price "25", "BEEN" and the city, and then the title a second time (Covers.swift:433-446; cell CollectionsAndPeople.swift:207-208, 221-223).
    - Ratings appear in the item sheet for every collection (:319-335), but the grid shows stars only when `kind.rates` (:233).
    - On iPhone the notebook row draws "● Parse" as an underlined link, but tapping it opens the page instead of parsing (LibraryView.swift:282-285). On iPad, Parse is a real button (:316).
    - Long topics: a topic card lists every note (LibraryView.swift:499-507). The prototype shows 5 and then "+N more" (library.js:672).
    - Removing an item opens a confirm with no message (CollectionsAndPeople.swift:379). The prototype says "It leaves Books, with its rating, tags and note." (library.js:981).
    Should: scale the fixed frames or use minHeight. Fix the plural. Hide decorative cover text from VoiceOver. Show the rating row only for collections that rate. Make the phone Parse a real button, or don't style it as a link. Cap topic cards at 5 with "+N more". Add the confirm message.
    Tag: FIX
    Done: ✓ 31e8ff9, f0a45d2, ec96ef0, 2195ab5
# Library: software architect review (Dec 19)

Lens: structural consistency. Each finding was traced in the source; the Swift was read, not built.
Items the Today architect report already covers (tracker tile maths, `performQuietly` on tracker setup,
sleep/water/Health) are left out. On the coordinator's question: `MiraFeatures/Library/Covers.swift`
holds only drawing code. The network calls in Features are the cover-loading views (finding 5).
The schema itself breaks no CloudKit rule: every Library property has a default or is optional, there
are no unique constraints, and `photo` is external storage.

1. [High] A Nebula import puts library items in the old status field and leaves their tags empty, so imported books are never "Reading" or finished and get no covers
   Where: Packages/MiraKit/Sources/MiraDomain/NebulaImport.swift:435-445 (list items), :466-481 (books), :479 and :543 (cover refs); MiraModel/Library.swift:158-159 (`statuses` is "read only to turn them into tags. Not shown"), :211-220 (`isDone`/`isStarted` read tags only); MiraServices/Covers.swift:62, 71 (`cover()` accepts only "url:" and "ol:" refs); Tests/MiraDomainTests/NebulaImportTests.swift:236 (the test checks `status`, which proves the bug rather than catching it)
   Now: imported items get `status` set from `shelf.statuses` and have no tags. A collection made by `addCollection` starts with starter tags, so `TagUpgrade` would skip it anyway. As a result, a book she was reading in Nebula is not Reading, a finished one is not done (the tracker picker at TrackerFlow.swift:32 still offers it), and the Now line stays empty. The fallback "Reading" shelf is built with `LibraryCollection(title:style:)` directly (:465-468), so it has no tags and no start or finish tag, and a tracker can never tag its books. `coverURL`/`imageURL` are stored as bare "https://…" strings, which `OpenLibrary.cover` rejects, so no imported item or tracker copy ever shows its cover.
   Should: import through the same path as the rest of the app. Make the shelf with `addCollection(title:source:type:)`, turn Nebula's status into a tag with `CollectionTags.word(forStatus:type:)` (or the collection's start and finish tags) and apply it through `setTags`, and store covers as `"url:" + url`. Change the test so it checks tags, `isDone` and `isStarted`. (Rule: one write path. README: statuses became tags in V3.)
   Tag: FIX
   Not done here: the importer moved to another engineer (review part 9)

2. [High] Deleting a collection leaves its trackers following trashed items, and Empty Trash then removes those items under them
   Where: MiraDomain/LibraryCommands.swift:301-307 (`delete(_ collection:)`); :25-27 (`collectionItem(id:)` checks only the item's own `deletedAt`); MiraFeatures/Library/CollectionsAndPeople.swift:174-177 (no tracker question) against :362 (the item sheet asks through `RemoveTrackedSheet`); MiraDomain/TrackerFlow.swift:122-141 (`remove(_:alsoTrackers:today:)` refreshes the copy first); MiraModel/Library.swift:173 (cascade); MiraDomain/Commands.swift:322 (purge)
   Now: when the collection is in Trash, `item(of:)` still finds its items. The Today tile keeps showing the item, and `logThing` keeps adding tags to an item in a deleted collection. A new book tracked from Today then creates a second "Books" collection, because `collections()` no longer sees the first. Empty Trash deletes the items by cascade without `refreshCopy`, so the tracker drops back to whatever copy it last saved at a log, and any later rename or cover change is lost. The tracker-flow spec (Design/tracker-flow, step 9) says "the tracker keeps its own copy … so it never breaks", and removing one item does keep that promise.
   Should: `delete(collection)` runs `refreshCopy` for every tracker that follows one of its items, as `remove(item, alsoTrackers:)` does, and the delete confirmation asks the same "remove from both?" question when trackers are affected. `collectionItem(id:)` treats an item in a deleted collection as gone. Add a domain test: track a book, rename it, delete the collection, empty Trash, and check that the tile still has the new title.
   Tag: FIX
   Done: ✓ 31e8ff9

3. [High] Photos are stored far larger than intended, and some are not shrunk at all; widgets load them whole
   Where: MiraFeatures/Library/CollectionSheets.swift:607-633 (`PhotoData.shrink`); MiraFeatures/Today/TrackerFlow.swift:642-644 (link picture passed through raw) → MiraDomain/TrackerCommands.swift:151 (`i.photo = pick.photo`); App/MiraWidgets/WidgetReader.swift:173 (`cover: item?.photo`) → App/MiraWidgets/Kit.swift:181
   Now: `UIGraphicsImageRenderer(size:)` uses the screen's scale, so the "1200 points" limit gives 2400–3600 px JPEGs. The comparable capture code sets `format.scale = 1` (Root/CaptureSheets.swift:400-401). On Mac, `shrink` only re-encodes and never resizes. When the image can't be decoded, it keeps the original bytes. A recipe or link added from the tracker flow skips `shrink`, so a multi-MB PNG goes into CloudKit. Every such photo syncs as an asset to every device. The widget decodes the full image inside its small memory budget, and `PhotoData.image` decodes it on the main thread at each render (CollectionsAndPeople.swift:19, Covers.swift:653).
   Should: one image helper below Features (MiraServices or MiraDesign) that every photo write calls, including `trackThing` and `addPhotoItem`. It should resize to a fixed pixel size with scale 1 on both platforms. Widgets get a small thumbnail. Add a test that the stored size is capped.
   Tag: FIX
   Done: ✓ 31e8ff9

4. [Medium] Removing a collection item doesn't put it in Trash, and the soft-deleted rows are never purged
   Where: MiraDomain/LibraryCommands.swift:422-429 (`remove(_ item:)` sets `deletedAt`); MiraDomain/Trash.swift:10-11 (no `.item` case); MiraDomain/TrackerFlow.swift:155 (`follow` soft-deletes the tracker it makes, at every swap)
   Now: a removed item gets only the toast's Undo. After that it can't be brought back, yet it stays in the store and in CloudKit for good, with its external-storage photo. Collections and people say "deleted · in Trash" and can be restored. Every book swap also leaves another hidden Tracker row that nothing purges.
   Should: add `.item(CollectionItem)` to `Trashed` so items can be restored and are purged with Trash. In `follow`, hard-delete the throwaway tracker, or don't create it: split `trackThing` so `follow` can reuse the item part.
   Tag: FIX
   Done (Trash half): ✓ ec96ef0. Not done: `follow` still soft-deletes its spare tracker

5. [Medium] Cover loading: three image views, no memory cache, decoding on the main thread, a dead second Open Library client, and covers the widget can't see
   Where: MiraFeatures/Library/CollectionsAndPeople.swift:11-45 (`CoverView`), CollectionSheets.swift:586-605 (`RemoteCover`), MiraDesign/CoverArt.swift:11, 67-68 (an `AsyncImage` path no caller uses); MiraServices/Covers.swift:3-57 (`BookMatch`, `OpenLibrary.search`/`parse`: unused, and a second copy of Catalogues.swift:108-122); Covers.swift:24 (cache in the app's private Caches), :66 and :76 (no timeout; Catalogues uses 10 s at Catalogues.swift:287)
   Now: each cover view runs its own `.task` against an actor named `OpenLibrary` that loads every catalogue's covers. Each appearance reads the file from disk and decodes it on the main actor. Two views showing the same ref at once download it twice. Because the cache lives in the app's own Caches folder, the widget never gets catalogue covers: Today shows the real cover, and the widget shows a drawn one (WidgetReader.swift:173 passes only `photo`).
   Should: one `CoverStore` in MiraServices with a memory cache, a disk cache in the App Group container, de-duplication of requests already in flight, downsampling off the main thread and a timeout. Have one view use it. Delete `OpenLibrary.search`/`BookMatch` and CoverArt's unused `imageURL`.
   Tag: FIX
   Not done: CoverStore (memory/App Group cache, de-dup, off-main decode) left for a later pass

6. [Medium] Making an item from a catalogue match is written twice, and views set model fields themselves
   Where: MiraFeatures/Library/CollectionSheets.swift:442-455 (AddItemSheet sets sourceID, type, total, runtime, year, link on the new item inside the closure) against MiraDomain/TrackerCommands.swift:145-151 (`trackThing` sets the same fields, plus photo but not year); CollectionSheets.swift:553-556 (`item.link = l`), :308-313 (`col.style = style` after `addCollection`)
   Now: the same book gets a year when it is added from the Library and none when it is added from the Today tracker flow. A photo is kept from Today but not from the Library. The rule "never mutate models from a view" is broken in three places, inside `session.perform` closures.
   Should: one command, for example `addItem(from: CatalogueMatch / ThingPick, to:)`, that both AddItemSheet and `trackThing` call. Give `addPhotoItem` a `link:` parameter, and give `addCollection(title:source:type:)` a `style:` parameter.
   Tag: FIX
   Done: ✓ ec96ef0

7. [Medium] A person's name is matched three ways, and the birthday card reintroduces the "Al" bug that sweep 11 fixed
   Where: MiraFeatures/Library/CollectionsAndPeople.swift:441 (gift: `title.lowercased().contains(p.name.lowercased())`); :177-181 (person page: `\b` regex, sweep 11); MiraParse/RuleParser.swift:284-290 (parser: whole word, or substring for names with a space); the name→Person step is copied at MiraDomain/Filing.swift:196, :630, Ask.swift:244, Commands.swift:261, and MiraFeatures/Root/AddSheet.swift:180-181, which fetches `Person` from `session.commands.context` inside a view
   Now: for Al, "Buy salt is in Anytime" appears on the birthday card. None of the three rules is in a Query. Two people with the same name (a CloudKit merge, or a second Sam) are both tagged by every copy of `people.filter { p.people.contains($0.name) }`.
   Should: one word-match rule in MiraCore, tested, used by the parser, the person page and a `queries.giftIdea(for:)`. Add one `queries.people(named:)` for the five copies, and remove the fetch from AddSheet.
   Tag: FIX
   Done: ✓ 31e8ff9, f273e23

8. [Medium] A deleted person still shows on tasks, in the editor and in the export
   Where: MiraDomain/LibraryCommands.swift:204-214 (`delete(_ person:)` soft-deletes and keeps the relationship; its comment says "the tag goes"); filtered only at MiraFeatures/Library/LibraryView.swift:587 and :845; not filtered at MiraFeatures/Today/TodayView.swift:388 ("With"), MiraDomain/EntryDraft.swift:63 → MiraDesign/ItemEditor.swift:219-222 (shows an "@name ×" chip and saves the link again), MiraDomain/DataTransfer.swift:71 (export)
   Now: after "Zoya deleted · in Trash", Today's event sheet still says "With Zoya", the editor still shows her chip, and the export still lists her name on entries.
   Should: one accessor (for example `Entry.livePeople`, or a Query) that leaves out deleted people, used everywhere `entry.people` is read. The Undo's `person.entries = entries` (:211) then has nothing to restore and can go.
   Tag: FIX
   Done: ✓ f0a45d2

9. [Low] Item-state rules live in a view file and repeat what MiraCore and MiraModel already know
   Where: MiraFeatures/Library/Covers.swift:670-675 (`isSetAside` matches the English words "stopped", "did not finish", "gave away" and "dropped"; `isWaiting`), :514-517 (`CollectionStage.ordered`), :28-65 (`CollectionKind` works out the type from the title and look, though `collection.itemType` exists; `label(_:)` is unused and its words disagree with MiraCore/CollectionSources.swift:254-269, for example "Read" against "Completed" and "Want to read" against "To be read"); compare `isDone`/`isStarted` at MiraModel/Library.swift:211-220
   Now: a collection whose tag is "Abandoned" never reads as set aside. A collection titled "Recipes to try" with the poster look gets stars, and one called "Shows" holding films is treated as shows. The order on the shelf can't be tested.
   Should: move `isSetAside`, `isWaiting` and the ordering next to `isDone` (MiraModel or MiraCore) and test them. Base `rates` on `itemType`, and delete `CollectionKind.label`. Whether "set aside" should become a third smart tag is a product call.
   Tag: FIX
   Done: ✓ f0a45d2

10. [Low] Any catalogue error reads as "Couldn't reach …"
    Where: MiraServices/Catalogues.swift:296-300 (every non-2xx response becomes `URLError(.badServerResponse)`), :83-84 (counted as `failed`), CollectionSheets.swift:435
    Now: a wrong or expired TMDB key (401), or rate limiting (429), tells her to check her connection.
    Should: tell an auth or limit error apart from an offline one. For a TMDB 401, use the same "needs a TMDB key" path that `canSearch` already uses (CollectionSheets.swift:274).
    Tag: FIX
    Done: ✓ ec96ef0

11. [Medium] Most of the Library sweep fixes have no test, and the network clients have none either
    Where: Tests/MiraDomainTests/LibrarySweepTests.swift has two tests (sweep 3 and 9) for the 13 Library/Notebook/Inbox items. Sweep 6 (Now strip numbers) lives in `thingProgress`, MiraFeatures/Today/TrackerFlow.swift:1119. Sweep 11 (whole-word names) is at CollectionsAndPeople.swift:177. Sweep 12 ("1 book") is in `CollectionNowLine.countLabel`, Covers.swift:346. All three are in Features, which no test target depends on (Package.swift:43-45). Nothing tests `Catalogues` decoding, cover refs, `PhotoData`, `delete(person)`, `delete(collection)` with a tracker, or the Nebula import's tags.
    Now: findings 1, 2 and 7 are fixed behaviour drifting back, or new paths that no test covers.
    Should: move `thingProgress`, `countLabel` and the name match into MiraCore or Queries and test them. Add decode tests for each catalogue from fixture JSON (MiraDomainTests already depends on MiraServices), plus domain tests for findings 1, 2, 4 and 8.
    Tag: FIX
    Done (part): ✓ 31e8ff9, f0a45d2, ec96ef0 (delete collection with a tracker, photos, deleted person, Trash, catalogue errors, names). Not done: thingProgress/countLabel moves and catalogue decode fixtures
