# Mira

A digital planner for iPhone, iPad, Mac and Watch. You write freely, tap Parse, and Mira
files each line into tasks, events, habits, notes, projects and people. Every page is
drawn from that structure.

Built from the engineering hand-off doc and the clickable prototype (both in the Mira
project). When they disagree, the doc wins on architecture. The prototype sets the look and style;
where it disagrees with logical, usable behaviour, logic wins, and the change is listed for
astrid in `Design/process/logic-over-prototype.md`.

## Getting started on a Mac

You need Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
cp Config/Local.xcconfig.example Config/Local.xcconfig   # then add your Team ID
xcodegen                                                 # makes Mira.xcodeproj
open Mira.xcodeproj
```

Schemes: **Mira** (iPhone and iPad, with the widgets), **MiraMac** (the Mac app) and
**MiraWatch**. Debug builds open on your real data. To open on the prototype's world,
Thursday December 17, held in memory, tick `-MiraPreviewWorld YES` under the scheme's
Run › Arguments. Product › Test (⌘U) runs the package tests and the iPhone walkthrough
(UI tests that tap through each place and keep screenshots in the test report).

iCloud sync, the App Group (widgets read the store through it) and Health need your team:
turn them on in `Config/Local.xcconfig` as the example shows.

The Xcode project is generated from `project.yml` and is not committed. Change
`project.yml`, then run `xcodegen` again.

## Layout

```
App/Mira/              The app's entry point and wiring (iPhone, iPad and Mac share it)
App/Shared/            The shared store and App Intents (Siri, Shortcuts, widget buttons)
App/MiraWidgets/       Today, Habits and Countdown widgets
App/MiraWatch/         The Watch app: Now and next, Tasks, Habits, Capture
App/MiraUITests/       The iPhone walkthrough
Packages/MiraKit/
  MiraCore             Plain Swift: days, repeat rules, habit and project math, the date
                       and time parser, Undo. No Apple-only frameworks, so it builds and
                       tests on Linux too.
  MiraModel            SwiftData models and schema versions, CloudKit-ready
  MiraDomain           Queries (what screens read) and Commands (the one write path)
  MiraParse            The notebook reader: rules, the on-device model, Vision
  MiraServices         EventKit, HealthKit, notifications, Open Library covers
  MiraDesign           Tokens, fonts, components, pickers, Move to, the item editor
  MiraPreviewData      The prototype's Dec 17 world as Swift fixtures
  MiraFeatures         Screens, one folder per place
Config/                Build settings; your team goes in Local.xcconfig
scripts/               make_colors.py builds the colour asset catalog from the tokens
```

Each layer depends only on the ones below it: Features → Design / Services → Domain → Model → Core.

## Rules the code keeps

- **Derive, don't store.** Counts, streaks, progress and "next step" come from `Queries`,
  never from a value saved on a screen.
- **One write path.** Every change goes through `Commands`, and every command returns an
  `Undo` that the toast offers.
- **One editor, one set of pickers, one Move to sheet.**
- **CloudKit rules from day one.** Every stored property has a default or is optional,
  every relationship is optional, no unique constraints, and the schema is versioned.
- **Colour means time or state.** No category colours. Tracker colours are the one exception.

## One store, many processes

- **The app migrates and syncs; nothing else does.** The iPhone, iPad and Mac app (and, on the
  Watch, the Watch app) open the store with iCloud and run its migrations. Widgets, the intents
  they run, and the Watch's complications open the App Group's file with iCloud off, and only
  when it is already at the current schema (`MiraStoreFactory.openWithoutMigrating`). Without
  an App Group, or before the app has opened since an update, they show "Open Mira once to
  finish setting up" and write nothing.
- **Launch recovery never moves a healthy store aside.** Only a file that isn't a store at all
  is kept as a dated copy; a busy store, or one from a newer Mira, is left alone.
- **One "store changed" path.** After a write, an intent reloads the widgets and posts
  `StoreChanges`; the app and the Watch app listen for it, for the store's remote-change
  notification and for iCloud imports, and refresh (which replans nudges and reloads widgets).
- **How data reaches the Watch: iCloud, with push.** The Watch app syncs the same CloudKit
  store on its own and gets iCloud's silent pushes (`aps-environment` in
  App/MiraWatch/MiraWatch.entitlements, the remote-notification background mode), then
  reloads its complications. There is no WatchConnectivity link.

## Status

- Phases 0 to 4 are in: foundation; Today, Notebook, Parse and Inbox; Calendar, Vision,
  nudges and Health; Library, Search, Ask Mira, Settings, onboarding, import and export.
- Phase 5 (the Mac app, the Watch, widgets and App Intents) is being built.
- TestFlight needs your team and an App Store Connect record, which you create.

## Fonts

Fraunces, Inter and Caveat are bundled under the SIL Open Font License; the licence texts
are next to the font files in `MiraDesign/Resources/Fonts`.
