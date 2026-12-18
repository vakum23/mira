# What Mira takes from Nebula (read-only study of ~/Documents/nebula, Dec 18)

## New card (Nebula `UserCardSheets.swift` NewCardSheet, `UserCard.swift`)
Step 0: emoji + name ("Name it — Playing, Energy, Saving for Japan…"), "What kind of card?" with five
rows: A thing · A daily check · A number · A few words · A place. Name suggests kind/source.
Step 1 ("Look up from" / "Answer with" / "Track as"): a radio list of sources, then fields:
- thing: books, shows & films, anime & manga, podcasts & audiobooks, Apple Music, video games,
  recipes, art, any link, nothing (type it). (Spotify left out of Mira.)
- check: faces, 1–5 scale (labels for 1 and 5), yes/no, a number (unit, daily goal), Apple Health;
  "Ask in Start your day" / "Ask in End your day".
- number: progress to a goal (goal, start, unit, before/after), running total (all time / this
  month), days since, days until, Apple Health (metric, goal), calendar (events containing a word).
- words: one line / a short list. place: search or "where I am now", map, weather.
Config is one Codable JSON blob with defaults for every key (no migration for new settings).
History entries: log (answer/number), archive (finished thing), day (snapshot).
Editing: one sheet per kind (search + results with covers, paste a link, title/subtitle/note,
"Finished this one" archives; numbers have +1/+5/+10, other amount, recent with remove).
Settings: name, kind (locked), source, emoji, colour (palette + custom), Delete with Undo.
Arrange: long-press, drag to reorder, minus to hide, resize.

## Sources (no Spotify)
- Books: Open Library search.json + covers.openlibrary.org (no key).
- Shows & films: TMDB /3/search/multi (needs a key → Config/Local.xcconfig MIRA_TMDB_KEY).
- Podcasts/audiobooks, Apple Music songs: iTunes Search (no key).
- Anime & manga: AniList GraphQL (no key).
- Art: Art Institute of Chicago API (no key, AIC-User-Agent header).
- Games: Nebula uses RAWG via its own worker; keyless fallback is Wikipedia "Infobox video game".
- Recipes: Nebula uses Spoonacular via its worker; Mira uses link previews (LPMetadataProvider).
- Any link: LPMetadataProvider.

## Zoom box (Nebula `HandwritingZoomBox.swift`)
240 pt strip at the foot, its own PKCanvasView; strokes scale by k = target.width / padWidth and
translate to the target origin on the page; coral target rect on the page; auto-advance when a
stroke passes 76% of the strip (650 ms, cancelled by pen-down); ◀ ▶ ↵ × buttons; new line moves
y by line height and x back to the margin. Pinch zoom: canvas zoomScale 1…3, paper inside the
scroll content so it zooms with the ink.
