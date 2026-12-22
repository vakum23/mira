# Design system audit (Dec 21, build 8)

The owner's complaint was that touching one area breaks others. The cause is screens that draw their own copy of a shared piece instead of using MiraDesign's. This file counts those copies in `Packages/MiraKit/Sources/MiraFeatures` (59 files). It lists counts and places only.

Under the scope freeze (Dec 21), nothing moves in build 8. Every move below is for build 9. `DesignGuardTests` ("Design guard") stops the count from growing. Its allowlist is `Tests/MiraDomainTests/DesignGuardAllowlist.txt`, with one line per pattern and file.

## Guarded patterns (counted by the test)

| Pattern | Copies | Files | Shared piece |
|---|---|---|---|
| Literal `.frame(width:` / `.frame(height:` | 363 | 40 | `MiraTheme.Metrics` (`controlHeight`, `chipHeight`, radii), `RowDensity` |
| Hand-built tab or segment (`x == y ? ink : sub`) | 3 | 2 | `MiraSegment`, `SectionTabs` |
| Hand-built toast | 0 | 0 | `session.show`, `toastHost` |
| Title + `Spacer` + trailing `Text` header | 11 | 9 | `CardHeader`, `PageHeader`, `FoldSection` |

The frame copies cluster in a few files: CalendarPages 51, NotebookView 37, SettingsView 24, HabitsAndAnytime 22, StationerySchedule 20, Covers 17, VisionView 17. Many of these are drawing sizes (cover art, ruler marks, dots) and correctly stay literal. Build 9 should turn the control and row sizes into metrics and leave the drawing sizes on the allowlist.

The tab copies are VisionView:266 (the project status filter), VisionView:512 and WeeklyReset:121.

The header copies are in Ask, CalendarPages (2), Inbox, Search, TrackerFlow (2), TrackerQuickActions, TrackerTiles, HabitsAndAnytime and VisionView.

## Other patterns (counted by hand, not guarded yet)

- **Task, event and habit rows:** the shared `MiraTaskRow` is used 3 times. There are three row views of their own: `AgendaRow` (CalendarPages:334), `TodayTaskRow` (TodayCards:672) and `HabitRow` (HabitsAndAnytime:352). StationerySchedule draws its own box, repeat mark and time.
- **Project rows and cards:** three of their own. `ProjectRow` (ProjectRows:65), `FocusProjectCard` (ProjectRows:117) and `AreaCards` (VisionView:293). These are moving in build 9: the projects engineer is adding a shared project row and page header.
- **Page and section headers:** the 11 above, plus the collection and person headers in Library. These are moving in build 9: the Calendar engineer is adding the collection and person headers.
- **Empty states:** 36 hand-set "No …" / "Nothing …" lines across 14 files, against 20 uses of the shared `PencilNote`.
- **Progress rows:** two bars of their own, `GrowBar` (VisionView:520) and `ThinBar` (ProjectRows:29), plus 8 inline capsule bars sized by a fraction.

## Moving in build 9

Vision, the project and area pages, Library headers and Calendar rows (other engineers are working there). The screens that were safe to move (Settings, Inbox, Search, Ask, Onboarding and the Today cards apart from the schedule) are also build 9, under the scope freeze.

Each time copies are removed, lower the matching allowlist line. The test prints the lines that can shrink.
