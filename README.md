# Mira

A digital planner for iPhone, iPad, Mac and Watch. You write freely, tap Parse, and Mira
files each line into tasks, events, habits, notes, projects and people. Every page is
drawn from that structure.

Built from the engineering hand-off doc and the clickable prototype (both in the Mira
project). When they disagree, the doc wins on architecture and the prototype wins on look
and behaviour.

## Getting started on a Mac

You need Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
cp Config/Local.xcconfig.example Config/Local.xcconfig   # then add your Team ID
xcodegen                                                 # makes Mira.xcodeproj
open Mira.xcodeproj
```

Run the **Mira** scheme on an iPhone or iPad simulator. Debug builds open on the
prototype's world, Thursday December 17, held in memory. Product › Test (⌘U) runs the
domain tests.

The Xcode project is generated from `project.yml` and is not committed. Change
`project.yml`, then run `xcodegen` again.

## Layout

```
App/Mira/              The iOS and iPadOS app: entry point and wiring only
Packages/MiraKit/
  MiraCore             Plain Swift: days, repeat rules, habit and project math, the date
                       and time parser, Undo. No Apple-only frameworks, so it builds and
                       tests on Linux too.
  MiraModel            SwiftData models and schema versions, CloudKit-ready
  MiraDomain           Queries (what screens read) and Commands (the one write path)
  MiraDesign           Tokens, fonts, components, pickers, Move to, the item editor
  MiraPreviewData      The prototype's Dec 17 world as Swift fixtures
  MiraFeatures         Screens, one folder per place
Config/                Build settings; your team goes in Local.xcconfig
scripts/               make_colors.py builds the colour asset catalog from the tokens
```

Each layer depends only on the ones below it: Features → Design → Domain → Model → Core.

## Rules the code keeps

- **Derive, don't store.** Counts, streaks, progress and "next step" come from `Queries`,
  never from a value saved on a screen.
- **One write path.** Every change goes through `Commands`, and every command returns an
  `Undo` that the toast offers.
- **One editor, one set of pickers, one Move to sheet.**
- **CloudKit rules from day one.** Every stored property has a default or is optional,
  every relationship is optional, no unique constraints, and the schema is versioned.
- **Colour means time or state.** No category colours. Tracker colours are the one exception.

## Status

- Phase 0 (setup) and phase 1 (foundation) are in. The app opens on a workbench that
  shows the schedule, task rows, habits, pickers and components against the real model.
- Phase 2 (Today, Notebook, Parse, Inbox, iCloud sync) is next.

## Fonts

Fraunces, Inter and Caveat are bundled under the SIL Open Font License; the licence texts
are next to the font files in `MiraDesign/Resources/Fonts`.
