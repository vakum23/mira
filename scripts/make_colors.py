#!/usr/bin/env python3
"""Builds MiraDesign's Colors.xcassets from the prototype's tokens (css/tokens.css).

Run it again after changing a token here; the asset catalog is generated, not hand-edited.
"""
import json, os, sys

# name: (light, dark). Values from the prototype's css/tokens.css.
TOKENS = {
    "paper": ("#F4F1EC", "#1E1B19"),
    "paper2": ("#EEEAE3", "#26221F"),
    "card": ("#FFFFFF", "#2A2623"),
    "cardWarm": ("#FFFDF8", "#2C2824"),
    "line": ("#E6DED0", "#3A3430"),
    "rule": ("#E5DED2", "#3A3430"),
    "ruleDot": ("#E2DACE", "#34302B"),
    "ink": ("#2A2622", "#F2ECE3"),
    "sub": ("#6F6960", "#B9B0A4"),
    "faint": ("#A39C92", "#8A8278"),
    "pencil": ("#A9A39A", "#77706A"),
    "pencil2": ("#B9AC98", "#6F665B"),
    "accent": ("#D18A26", "#E9A84A"),
    "accent2": ("#E9A84A", "#E9A84A"),
    "accentSoft": ("#FBF0DC", "#3A2E1E"),
    "accentInk": ("#9A6420", "#E2B06A"),
    "margin": ("#EFB7B7", "#6B3D3D"),
    "chip": ("#F1ECE3", "#34302B"),
    "chipInk": ("#6F6252", "#C9BFB1"),
    "dark": ("#2B2320", "#F2ECE3"),
    "onDark": ("#FFFFFF", "#1E1B19"),
    "danger": ("#B9503A", "#D9735C"),
    # The soft button (build 14, 5.16): paper2 in light; a step lighter than the card in dark,
    # where paper2 sat darker than the card. Palette.swift works it out per theme; these are Ink's.
    "softButton": ("#EEEAE3", "#3F3C39"),
    "softButtonHover": ("#E6DED0", "#504D4B"),
    # The one approved exception to "colour means time or state": tracker colours.
    "trackerWater": ("#5E97E0", "#7DB0EA"),
    "trackerWaterSoft": ("#B9D7F7", "#2A3A4F"),
    "trackerSteps": ("#E06A9B", "#EE86B0"),
    "trackerStepsSoft": ("#F3D7E2", "#4A2A38"),
    "trackerSleep": ("#8776C9", "#B9B0D8"),
    "trackerSleepSoft": ("#E2DBF6", "#35304A"),
    "trackerMindful": ("#4C9E90", "#6FC7AE"),
    "trackerMood": ("#F2B65E", "#EDB75E"),
    "trackerWaterFill": ("#7DB0EA", "#5E97E0"),
    "trackerGlass": ("#F4F8FE", "#2F343B"),
    "trackerGlassLine": ("#9DB8DC", "#5A7090"),
    "trackerStepsDeep": ("#B8476F", "#E06A9B"),
    "trackerStepsFlag": ("#F7D3E0", "#4A2A38"),
    "trackerSleepNum": ("#2E2A4A", "#EDE8FF"),
    "trackerSleepLabel": ("#6B6488", "#B9B0D8"),
    "trackerMindfulGlow": ("#9ED3DB", "#3F7F86"),
    "trackerMoodInk": ("#C98A3A", "#E2B06A"),
    "trackerReading": ("#4FA87E", "#6FC79A"),
    "trackerGame": ("#5E7FD0", "#8AA3E6"),
    "trackerWatching": ("#C2577A", "#E07FA0"),
    "trackerWatchingSoft": ("#F1D3DD", "#4A2A36"),
    # Today's pieces (components.css and its dark theme).
    "skyA": ("#EAF1FA", "#26303D"),
    "skyB": ("#FBF6EC", "#2E2A26"),
    "skyC": ("#FFF1DA", "#3A2E1E"),
    "skyNightA": ("#E3E1EA", "#23223A"),
    "skyNightB": ("#E9E3E8", "#3B3152"),
    "skyNightIcon": ("#6F64A8", "#9C92D6"),
    "sun": ("#E6A23C", "#E9A84A"),
    "warmA": ("#FBF0DC", "#3A2E1E"),
    "warmB": ("#FFF9EF", "#2E2822"),
    "warmRing": ("#F1E2C4", "#4A3A24"),
    "ritualStart": ("#FFF6E6", "#3A2E1E"),
    "ritualCell": ("#FFFCF7", "#33302D"),
    "ritualCellLine": ("#F3EFEA", "#3A3430"),
    "handPlaceholder": ("#C7BBA8", "#6F665B"),
    "habitTrack": ("#ECE5DA", "#3D3631"),
    "habitFill": ("#5A5148", "#D9CFC2"),
    "habitDisc": ("#3A332C", "#E9DFD2"),
    "habitTick": ("#FFFFFF", "#2A2623"),
    "pageInk": ("#2E3A5A", "#C9D4F2"),
    "pageRule": ("#EDE5D6", "#3A3430"),
    "highlight": ("#FADE78", "#8A7034"),
    "schedLabel": ("#A88F6A", "#A8916E"),
    "pencilWarm": ("#9C8A72", "#A8916E"),
    "bracket": ("#CFC7BB", "#4A423B"),
    # The check: an empty ring, then filled dark with a white tick.
    "checkRing": ("#CFC6B8", "#5A524A"),
    "checkDone": ("#3A332C", "#E9E1D4"),
    "checkTick": ("#FFFFFF", "#1E1B19"),
    # The notebook: in dark mode the page stays a lit sheet (prototype library.css, dark theme).
    "notebookSheet": ("#FFFDF8", "#F3EBDD"),
    "notebookRule": ("#EBE2D3", "#E2D7C4"),
    "notebookDot": ("#D3C8B7", "#D3C8B7"),
    "notebookGrid": ("#EFE7DA", "#E8DECE"),
    "notebookIcon": ("#5A5148", "#CFC6B8"),
    "notebookDotRing": ("#E2DACE", "#77706A"),
    # Her handwriting off the notebook page (Inbox, the parse review, capture): navy, pale in dark.
    "handInk": ("#2E3A5A", "#B9C7EA"),
    "suggestedLine": ("#CDBFAA", "#5A524A"),
    # Vision (vision.css and its dark theme): rings and bars, and the warm "lit" washes.
    "visionTrack": ("#ECE5DA", "#3A3430"),
    "visionFill": ("#4A423A", "#E8DFD2"),
    "visionBarTrack": ("#EDE6DA", "#3A3430"),
    "visionSoon": ("#FFF8EA", "#2A2623"),
    "visionMet": ("#FFFBF3", "#2A2623"),
    "visionNextLit": ("#FFF6E6", "#2A2623"),
    "visionRoutine": ("#FFFAF0", "#2A2623"),
    "visionNextRule": ("#EADFC9", "#3A3430"),
    "visionStreak": ("#D9A24E", "#E9A84A"),
    # Settings and the welcome (review part 8): Mira's handwriting on a card, the synced dot,
    # and a switch that is off.
    "synced": ("#5BA86B", "#6BB37E"),
    "switchOff": ("#DCD4C7", "#4A433D"),
    # Library: people, shelves and notes, light and dark (library review, Dec 19; library.css:795-810).
    "libAvatarA": ("#FBF6EC", "#3A3430"),
    "libAvatarB": ("#EDE3D2", "#2A2623"),
    "libAvatarInk": ("#6F6960", "#CFC6B8"),
    "libGlow": ("#FFF6E6", "#3A2E1E"),
    "libHeaderGlow": ("#FBF3E4", "#33291F"),
    "libBadge": ("#4A3F37", "#5A4D42"),
    "libBoardA": ("#E4D5B8", "#5A4D3C"),
    "libBoardB": ("#D3BF99", "#463B2E"),
    "libNoteRule": ("#EDE3D2", "#3A3430"),
    "libSheet": ("#FFFDF8", "#F3EBDD"),
    "libSheetInk": ("#2A2622", "#2E3A5A"),
    "libSheetRule": ("#E6DCCB", "#E2D7C4"),
    "libPinA": ("#F2CF86", "#F2CF86"),
    "libPinB": ("#B07A2C", "#B07A2C"),
    "libStar": ("#D18A26", "#E9A84A"),
    "libStarOff": ("#E6DED0", "#4A423B"),
    # A raised thing's shadow (the warm brown of the card shadow); black in dark mode, where a
    # brown shadow reads as a stain (calendar review, designer 2).
    "shadow": ("#5A3D14", "#000000"),
    # The Watch (prototype pages.css `.dev-watch`): its card, the nudge's amber gradient, and
    # the dark ink on the amber mic orb and Done button.
    "watchCard": ("#1E1C1B", "#1E1C1B"),
    "watchNudgeTop": ("#3A2A12", "#3A2A12"),
    "watchNudgeBottom": ("#1C1A18", "#1C1A18"),
    "watchOnAccent": ("#5A3A12", "#5A3A12"),
}

def comp(hexv):
    h = hexv.lstrip("#")
    return {k: f"0x{h[i:i+2]}" for k, i in (("red", 0), ("green", 2), ("blue", 4))} | {"alpha": "1.000"}

def main(out):
    root = os.path.join(out, "Colors.xcassets")
    os.makedirs(root, exist_ok=True)
    json.dump({"info": {"author": "xcode", "version": 1}}, open(os.path.join(root, "Contents.json"), "w"), indent=2)
    for name, (light, dark) in TOKENS.items():
        d = os.path.join(root, f"{name}.colorset")
        os.makedirs(d, exist_ok=True)
        data = {
            "colors": [
                {"color": {"color-space": "srgb", "components": comp(light)}, "idiom": "universal"},
                {"appearances": [{"appearance": "luminosity", "value": "dark"}],
                 "color": {"color-space": "srgb", "components": comp(dark)}, "idiom": "universal"},
            ],
            "info": {"author": "xcode", "version": 1},
        }
        json.dump(data, open(os.path.join(d, "Contents.json"), "w"), indent=2)
    print(f"wrote {len(TOKENS)} colours to {root}")

if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "Packages/MiraKit/Sources/MiraDesign/Resources")
