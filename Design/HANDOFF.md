# Mira: hand-off for Claude Code (Dec 25, 2026)

You're picking up Mira, astrid's planner app: SwiftUI + SwiftData + CloudKit, for iPhone, iPad, Mac, Watch and widgets. The repo is github.com/vakum23/mira. Read CLAUDE.md and README.md first. Build and test with Xcode on this Mac. MiraCore also runs with `swift test`.

## Where things stand
- **Build 13** is on TestFlight (202612232157).
- **Build 14**, build 202612250859 from commit faa3469 on branch `b14-integrate`, was uploading to TestFlight at 6:45 AM ET on Dec 25.
  - First, confirm in App Store Connect that both the iOS and Mac builds arrived and processed.
  - If `b14-integrate` isn't merged into `main` yet, merge it and push. Don't build on `main` until it has 14.
- What 14 holds is in Design/ux-audit/build-13-fixes.md: all UX items through 5.99, plus A–AC from the hand check. It also has:
  - the mic crash fix
  - the Mac segmented-switch crash fix
  - keyboard-aware sheets
  - Esc leaving Settings on Mac
  - the list Return-key fix
- **Not proven on a real device:**
  - The mic crash fix: the cause was found by reading the code, with no crash log, and it was tested only with unit tests that call the callbacks from a background thread. Ask astrid to tap the mic on Ask on her iPhone in build 14.
  - Release launch and speed were timed only in the simulator, on a heavily loaded Mac. Cold launch took 4.4–5 s and a task card took about 1.4 s to open. Re-time them on an idle Mac, or on a device, before treating the launch as a problem.
- Release-checklist rules are in Design/process/release-gate.md (on `b14-integrate` until it's merged). Things deferred from 14 are in Design/process/b15-backlog.md.

## Build 15: keep it SMALL
1. **Planner header and navigation (astrid approved Dec 24).**
   - The mock is Design/mocks/build-15-nav/index.html; open it in a browser. The PNGs show the iPhone and iPad header. Build rules, where each old header item goes, and the order of work are in review-notes.md beside it. Follow its order: routing, day-aware schedule, iPhone shell + arrow test, lists, Mira pop-up, swipe, iPad header, tests.
   - Bottom tabs: Planner, Inbox, Mira (just the glowing circle), Vision, Library. Today and Calendar merge into Planner. Mira is a pop-up over the current screen, not a page.
   - Tab icons: Vision is "Soft C, Rounded peak" (a soft mountain with a flag). Library is "8, Gallery wall" (a gallery wall of frames, no books). The source is the icon sheet https://claude.ai/artifact/Kai5wZgraPU3Wra5ym16AY. Ask astrid for the SVGs if you can't open it.
   - On iPad, every day uses today's page layout, so nothing jumps when you change day. Mac keeps its current headers.
   - Header rules: the greeting never changes with the day. Day/Week/Month/Year is the only row of choices. Controls never move when the day changes (tap next 14 times without moving the finger). No accordions or folding.
   - Peace (astrid's designer friend) hadn't commented yet. Check with astrid before you start.
2. **15.1, 15.2 and 15.4** in Design/ux-audit/build-13-fixes.md: the schedule title overflow, the project name squeezed beside the time, and the next step hidden behind the keyboard.

Suggested for 16, not 15:
- Faster startup: move store opening and demo seeding off the first frame.
- One "Filed" list with Undo on every row (5.74).
- Place on Mira events (a schema change).
- 15.3: habits marked Apple Health should read Health.

## astrid's standing rules
- **Logic over the prototype.** Keep Mira's look, but where logical UI and the old prototype disagree, pick logical UI and tell astrid what changed. Judge screens by using the app like a person would.
- **The 33 picks astrid accepted win** over later design ideas (Design/feature-review/questions-decided.md). For example: Add, Siri or Ask with no day go to today; tracker steps keep Cancel/Save at the top.
- **One design system.** Shared rows, cards, headers, tabs, toasts and pickers live in MiraDesign; no hand-built copies. Everything adapts to every iPhone size, iPad (with split screen) and Mac. Every UI change ships on iPhone, iPad and Mac.
- **Chips only for small fixed sets**, and dropdowns when a list can grow. Dates have no Today/Tomorrow chips: a date is None or a date picker. Times use the shared MiraTimePicker.
- **Anything that looks tappable is tappable.** Everything the user makes can be reordered.
- **No personal data in sample or demo content**; astrid may share the app.
- **Testing (astrid, Dec 25):** after a fix, test ONLY the components it touched and keep going. Run the full suite once on the release candidate. Every bug astrid reports gets an automated test. One compile at a time, at most 2 simulators.
- **What holds an upload:** only a crash, lost or wrong data, something a person can't do or reach, or a bug astrid reported. Log everything else for the next build. Freeze the scope per build.
- **Before upload:** use each changed page by hand on iPhone, iPad and Mac in the demo world (`-MiraPreviewWorld YES`, an in-memory store with no iCloud). Bump the build number and read it back.
- **Give honest times.** Ask for everything you need from astrid once, at the start. Don't leave her Mac idle when she's said go.

## Safety on astrid's Mac
- Never commit Config/Local.xcconfig, which holds the team, entitlements and the TMDB key. Never print or commit keys or tokens. The CloudKit token lives in her Keychain.
- Schema changes need a new VersionedSchema and a migration stage. astrid deploys CloudKit Production herself. Read-only `cktool export-schema` is fine.
- Upload to TestFlight only with astrid's OK. Never submit to App Store review or change account settings.
- Deleting: you may clear Mira's own old build folders, test results and superseded archives when space runs low. Keep the archive of every uploaded build. Ask first before deleting simulators, Xcode's shared files, or anything else. Pause builds under 10 GB free.
- Never open astrid's real planner data. Open the Mac app only with `-MiraPreviewWorld YES`. Her Nebula backup (~/mira-private) and the Nebula source (~/Documents/nebula) are read-only and never go in the repo.
- Never type passwords, dismiss Apple Account prompts, or change system or security settings.
- Commit messages and PRs: no PR unless astrid asks.
