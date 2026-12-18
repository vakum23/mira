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
    # The one approved exception to "colour means time or state": tracker colours.
    "trackerWater": ("#5E97E0", "#7DB0EA"),
    "trackerWaterSoft": ("#B9D7F7", "#2A3A4F"),
    "trackerSteps": ("#E06A9B", "#EE86B0"),
    "trackerStepsSoft": ("#F3D7E2", "#4A2A38"),
    "trackerSleep": ("#8776C9", "#B9B0D8"),
    "trackerSleepSoft": ("#E2DBF6", "#35304A"),
    "trackerMindful": ("#4C9E90", "#6FC7AE"),
    "trackerMood": ("#F2B65E", "#EDB75E"),
    # The check: an empty ring, then filled dark with a white tick.
    "checkRing": ("#CFC6B8", "#5A524A"),
    "checkDone": ("#3A332C", "#E9E1D4"),
    "checkTick": ("#FFFFFF", "#1E1B19"),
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
