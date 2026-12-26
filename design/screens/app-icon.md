---
title: The app icon and the menu bar mark
status: draft-1 (accepted; the owner's answers of 2026-12-25 applied)
date: 2026-12-25
slice: "not planned yet; two: the icon with the README, a small one of its own, after the owner has made `AppIcon.icon` by hand; the mark with TM3, which builds the menu bar item"
artboards:
  [
    mockups/AppIcon.dc.html,
    mockups/AppIcon-Ideas.dc.html,
    "no -Dark variants: each holds its light and dark parts side by side",
  ]
related: ["[[timer-mac]]", "[[tokens]]", "[[principles]]"]
---

# The app icon and the menu bar mark (draft-1)

**The moon over water, and its light coming to you in three bars.** The far bar is faint. The near one is as wide and as bright as the moon itself.

MoonShine does the same with a year or a lifetime: the whole thing stays in view, and its light, cut into pieces one can take, reaches as far as today. The name is there twice, as the moon and as what it is for, light by which one sees the way. And a path of light on water has a property that suits a planner for one person: it always runs from the moon to the one who looks, so everyone on the shore has their own.

It could be mistaken for a sunset in a weather app. Three rules keep it apart (§ Do and don't).

## The ideas

All six are in `AppIcon-Ideas`, in one palette, so that the ideas are compared and not the colours.

| Idea                  | Shows                                                                                                           | Could be mistaken for           | At 16 px                        | Outcome                                                           |
| --------------------- | --------------------------------------------------------------------------------------------------------------- | ------------------------------- | ------------------------------- | ----------------------------------------------------------------- |
| **Path on the water** | the moon, and its light coming to you in three bars                                                             | a sunset in a weather app       | moon, horizon and near bar stay | **recommended**                                                   |
| Doors in line         | three doorways on one axis: from the first room you see the light in the last                                   | a chapel, an app about houses   | holds best                      | second: no moon, no night, so it needs explaining beside the name |
| The lit row           | rows of a field run to one far point, the moon lights one                                                       | a road in a maps app            | three rays stay                 | third: seen as a road first                                       |
| The whole disc        | a moon whose unlit part stays visible                                                                           | a sleep app, a dark mode switch | the unlit part almost goes      | out: too near the crescents the brief rules out                   |
| The year's line       | a spot of light on a long line in the floor, as in the cathedrals where the sun's spot told the day of the year | a slider, a television tower    | a dash is left                  | out                                                               |
| Squares in a square   | today inside its week, its quarter, its year                                                                    | a window manager                | holds                           | out: says nothing of light                                        |

## Construction

The canvas is 1024 × 1024: 64 steps of 16 px. Every edge falls on a whole step, and every part stands on the middle line, step 32.

| Part       | From–to, steps down | Width, steps | In px                                    |
| ---------- | ------------------- | ------------ | ---------------------------------------- |
| Moon       | 7–33                | 26           | circle at 512, 320, radius 208           |
| Horizon    | 35                  | all 64       | y 560; the water is all that is under it |
| Far bar    | 40–42               | 12           | 192 × 32 at 416, 640                     |
| Middle bar | 45–49               | 18           | 288 × 64 at 368, 720                     |
| Near bar   | 52–58               | 26           | 416 × 96 at 304, 832                     |

The ends of the bars are fully round. Between bars 3 steps; from the horizon to the far bar 5; from the moon to the horizon 2; above the moon 7 and under the near bar 6. The bars grow the way things on the ground do as they come nearer: 2, 4, 6 high and 12, 18, 26 wide.

The bars are few and thick on purpose. An `.icon` file has no drawings of its own for small sizes, the system shrinks the one there is, so the one there is has to hold at 16 px by itself.

**The rounded shape.** On macOS 26 the system cuts it: every layer is a full square, nothing in the files is rounded (HIG, App icons). For macOS 15 the picture carries the shape itself: 824 × 824 in the middle of 1024 × 1024, so a margin of 100, with continuous corners of radius 185.4. **No current Apple page gives these three numbers.** They come from the template Apple offered for macOS 11 and later, which Apple Design Resources no longer lists; they are quoted on Apple's developer forum, and by others' measurements the icons of the system's own apps still stand on that grid (§ Sources). The outline drawn on the boards for macOS 26, radius 266 on 1024, is a value others have fitted to the system's own rendering; it is for the drawings and the README only, and nothing in the app depends on it.

## Colours

| Part                      | Default                                   | Dark look             | Mono (clear and tinted)            |
| ------------------------- | ----------------------------------------- | --------------------- | ---------------------------------- |
| Night, from top to bottom | `#667CAE` → `#394C7C`                     | `#33446F` → `#212D51` | the system's glass                 |
| Water                     | `#1D2A44`, the value of `workSegmentText` | `#0C1120`             | dark grey, begin with `#404040`    |
| Far bar                   | `#5F73A0`                                 | the same              | the grey it turns to               |
| Middle bar                | `#8C9FC2`, the value of `workSegment`     | the same              | the grey it turns to               |
| Near bar                  | `#FBF2DF`                                 | the same              | the grey it turns to, nearly white |
| Moon                      | `#FBF2DF`                                 | the same              | `#FFFFFF`                          |

In the dark look only the night gets darker; the light stays as it is. Two values are those of tokens, because the middle bar and the water are the app's own work bar and its label. They are written out here: if a token changes, the icon does not. The other colours are the icon's own and are not used in the window.

Measured: the moon on the night 4.0 to 5.3 : 1; the bars on the water 3.0, 5.3 and 12.9 : 1; night against water at the horizon 2.4 : 1. In the dark look 9.0 to 10.3; 4.0, 7.0 and 16.9; 1.6. Nothing depends on hue: in greys, and with red, green or blue colour blindness, the same parts stay apart.

## Do and don't

Three things make it this mark:

1. **The near bar is as wide and as bright as the moon.** Today is made of the same light as the whole.
2. **The moon is whole and never touches the water.** A disc cut by the horizon is a sunset.
3. **The bars widen towards you.** Narrowing downwards they are a sunset again.

| Do                                                                         | Don't                                                      |
| -------------------------------------------------------------------------- | ---------------------------------------------------------- |
| keep the night blue                                                        | warm it to orange, pink or violet; make the moon yellow    |
| let the system cut the shape, light the edges, cast the shadows            | draw gloss, glow, a shadow or a rounded frame into a layer |
| use the flat picture where there is no glass: the README, the docs         | put a tick, a clock, stars or letters into it              |
| leave a quarter of its width free on every side when it stands beside text | use the icon, or the disc, as a sign inside the window     |

Inside the window a crescent, the SF symbol `moon`, already stands for a quiet line and for sleep. The mark's disc is always round, full or empty, and lives only in the Dock, the menu bar and the README, so the two never meet.

## Files

Under `design/assets/`, all of plain shapes: no clipping, no filter, no text, no style sheet. As they came to the Mac they also hold a signed record of origin in `<metadata>` (Content Credentials, about 8 KB: the file was provided by Claude). It draws nothing and names no person.

| File                        | What it is                                                         |
| --------------------------- | ------------------------------------------------------------------ |
| `layers/0-background.svg`   | the night; only if the gradient is not set in Icon Composer itself |
| `layers/1-water.svg`        | the water, a full-width rectangle                                  |
| `layers/2-path.svg`         | the three bars                                                     |
| `layers/3-moon.svg`         | the moon                                                           |
| `app-icon-macos15.svg`      | the flat picture in the shape of macOS 11–15, with its margins     |
| `app-icon-readme.svg`       | the flat picture to its edges, without margins                     |
| `menu-bar-mark.svg`         | the mark when nothing runs, 18 × 18                                |
| `menu-bar-mark-running.svg` | the mark while a timer runs                                        |

## macOS 26: Icon Composer

One file, `AppIcon.icon`, serves both systems. It is made by hand in Icon Composer, once: the inside of the file is not documented, so no script writes it. The app needs macOS 26.4 or later.

1. In Xcode: Xcode ▸ Open Developer Tool ▸ Icon Composer. A new file, saved as `AppIcon`.
2. **Background:** the icon's name in the sidebar, then Style ▸ Color ▸ All, Fill ▸ Gradient, From `#667CAE` To `#394C7C`. (Apple's page asks for background colours and gradients to be set here and not in the drawing.)
3. Drag `1-water.svg`, `2-path.svg` and `3-moon.svg` to the sidebar and give each a group of its own: Water, Path, Moon, the Moon in front. Three groups; four are the limit. Leave each layer's Fill on Automatic, which takes the colours of the file, and leave place and scale: every file is drawn on the full canvas.
4. Set the groups. These are values to begin with, to be judged by eye:

   | Group | Specular  | Blur, refraction | Translucency | Shadow                                       |
   | ----- | --------- | ---------------- | ------------ | -------------------------------------------- |
   | Water | Automatic | off              | off          | off: it would dirty the sky over the horizon |
   | Path  | Automatic | off              | off          | Neutral, weak                                |
   | Moon  | Automatic | off              | off          | off in Default and Dark, Neutral in Mono     |

   The moon has no shadow in colour: a light with a dark ring around it stops being a light. In Mono it is white on pale glass and needs one.

5. **Dark:** change the background's gradient and the fill of the water for this look only (§ Colours).
6. **Mono:** Icon Composer turns all colours to greys by itself; one part should be white, the one by which the icon is known. So the moon's fill `#FFFFFF`, the water's a dark grey, the bars as they come. Then Options ▸ Light, Dark and Tinted, with three or four tint colours, a pale one among them.
7. **Look at it** at the smallest preview size, in all six looks, in both renderings, 26 and 27, and once with Effects off. What to look for: the horizon is one clean line of light; the far bar is still there in Mono; no second line of light runs down the sides of the water.
8. Save it as `AppIcon.icon` in `Apps/Mac/Resources/` and build. `project.yml` needs no change: that folder is already a source of the target, XcodeGen takes `.icon` folders since 2.45.1 (CI pins 2.46.0), and the project already asks for an icon named `AppIcon`.

iPhone and iPad take the same file later.

## macOS 15: what is seen there

From the same file Xcode makes the pictures for older systems when it builds. They are Xcode's, similar to `app-icon-macos15.svg` but not the same.

| Way                                    | On macOS 26                                                   | On macOS 15                    | Costs                                                                          |
| -------------------------------------- | ------------------------------------------------------------- | ------------------------------ | ------------------------------------------------------------------------------ |
| **`AppIcon.icon` alone — recommended** | glass, six looks                                              | the version Xcode makes        | its details are Xcode's; to be looked at once on macOS 15                      |
| `AppIcon` in an asset catalogue alone  | the flat picture; no dark, clear or tinted drawing of its own | exactly `app-icon-macos15.svg` | ten pictures to export at every change                                         |
| both                                   | —                                                             | —                              | not a way: the current Xcode takes the Icon Composer file and leaves the other |

**If the asset catalogue is chosen:** `Assets.xcassets` in `Apps/Mac/Resources/`, an app icon set named `AppIcon`, for macOS a picture for each size. Ten PNGs from `app-icon-macos15.svg`: 16, 32, 128, 256 and 512, each at 1x and 2x.

```sh
for s in 16 32 128 256 512; do
  rsvg-convert -w $s -h $s app-icon-macos15.svg -o icon_${s}x${s}.png
  rsvg-convert -w $((s * 2)) -h $((s * 2)) app-icon-macos15.svg -o icon_${s}x${s}@2x.png
done
```

macOS 15 adds no shadow, so the icons beside it have theirs in the picture. The file has none, so that it stays plain shapes; for the catalogue add at export what the old template had: 28 px soft, 12 px down, black at 50 %, on the 1024 canvas.

## The menu bar mark

The moon, the horizon and one bar of light: a relative of the icon, not the icon made small. Three bars in one colour under a disc are a chess pawn; the long line of the horizon is what makes it a sky and water.

**Construction,** 18 × 18 pt, every edge on half a point, so that all of them are sharp at 2x: disc 9 across, centre at 9, 6 · horizon 15 × 1.5 at y 12 · bar of light 9 × 1.5 at y 15, as wide as the disc. Lines are 1.5 pt, the weight of the text beside it. One colour, a template image: the system makes it black, white or the colour of a selected item.

**Two states, two signs, neither of them a colour:**

| State                            | Disc                    | Light on the water |
| -------------------------------- | ----------------------- | ------------------ |
| nothing is counted: idle, paused | empty, a ring of 1.5 pt | no                 |
| a timer runs                     | full                    | yes                |

The horizon stays where it is, so nothing jumps when a timer starts. The mark never moves or pulses while a timer runs.

**The item** (`timer-mac.md` § The menu bar item). The mark takes the place of the `timer` glyph and stays there in every state; the rest follows it as specified:

| State           | Item                                                       |
| --------------- | ---------------------------------------------------------- |
| nothing running | the mark, empty                                            |
| one running     | the mark, full · emoji · `0:38`                            |
| two or three    | the mark, full · the earliest started · `+1` / `+2`        |
| paused          | the mark, empty · pause glyph · emoji · `0:38`, all dimmed |
| marked          | as running, `clock.badge.questionmark` after the time      |

What stands beside the mark while a timer runs is question 2 below:

| While a timer runs                  | Gives                                                                     | Costs                                                                                 |
| ----------------------------------- | ------------------------------------------------------------------------- | ------------------------------------------------------------------------------------- |
| **mark, emoji, time — recommended** | the same sign in the same place all day, and the line that is being timed | about 23 pt more than the specified item                                              |
| emoji and time, as specified        | the narrowest that names the line                                         | the item changes its face when a timer starts; the mark's running state is never seen |
| mark and time                       | one colour only, as Apple asks of a menu bar extra                        | a timer left running on the wrong line is not noticed without a click                 |

VoiceOver, nothing running: `MoonShine, no timer running`. Running: the string in `timer-mac.md`.

**In code:** two images in the asset catalogue, `MenuBarMark` and `MenuBarMarkRunning`, Render As ▸ Template Image, Preserve Vector Data on; the item's label is this image and one text.

## Beside the name in the README

`app-icon-readme.svg` goes to `docs/assets/`, as `app-icon.svg`. One file serves GitHub's light and dark page: the picture brings its own ground. The first line of the README becomes:

```md
# <img src="docs/assets/app-icon.svg" alt="" width="48" height="48" align="center"> MoonShine
```

The name stays text, and `alt` is empty because the name stands right beside it. When `AppIcon.icon` exists, Icon Composer can export a flat picture of it with the real glass; the README can take that instead.

## Checked, and not checked

- Drawn from the files at 1024, 512, 256, 128, 64, 32 and 16 px by two programs (Chromium and librsvg). At 16 px the moon, the horizon and the near bar stay; the two farther bars become a dim patch.
- The layers put on top of each other give the flat picture.
- Looked at beside other icons on 25 December 2026: the first results of the Mac App Store for eight words (moon planner, moonlight, moon water, sunset, horizon, goal planner, doorway, roadmap), about ninety icons. Among the planners seen nothing is near. The nearest are sunset apps: `Last Light` has a half sun on the horizon and three bars that get narrower, in orange on violet. This was a look, not a search of trade marks.
- **Not checked, because it needs a Mac with Xcode:** Icon Composer, the build, the flat version for macOS 15, a real Dock and a real menu bar. The six looks on the board are an imitation of the glass, good for judging contrast and shape, not more.

## Acceptance

1. Dock, Finder, the About window and ⌘Tab show the icon on macOS 26 and on macOS 15; no grey plate under it.
2. System Settings ▸ Appearance: in each icon style the moon, the horizon and at least two bars are seen.
3. In a Finder list at 16 px it is told from its neighbours at a glance.
4. The menu bar item on a light and a dark wallpaper, idle, running and paused: the state is told without colour, and the horizon does not move between states.
5. The README's first line on GitHub, light and dark: icon and name on one line, the middle of one at the middle of the other.

## The owner's answers

Owner, 2026-12-25 (`Claude outputs/next/design-icon-decisions.md`). No second round.

1. **The icon:** `Path on the water`. The owner's own word, 2026-12-25: yes. `Doors in line` stays in the files as the runner-up.
2. **The menu bar while a timer runs:** mark, emoji and time. Looked at once more on a real menu bar with TM3, before it is built: on a notched screen 23 pt are not free, and `emoji and time` is the way back.
3. **macOS 15:** Xcode's own flat version, from one `AppIcon.icon`.

Also:

- **The records of origin in the SVG files stay.** Nobody strips them.
- **What the owner does by hand:** `AppIcon.icon`, once, in Icon Composer, by the steps in § macOS 26. The agent then adds it to the target, looks at the build on macOS 26, and changes the README's first line in the same PR (§ Beside the name in the README). An SVG under `docs/assets/` is new for the guard: that slice's plan says what the guard checks there.
- **The menu bar mark** waits for TM3. Until then only the documents have it.

## Sources

Read on 25 December 2026.

- [HIG, App icons](https://developer.apple.com/design/human-interface-guidelines/app-icons) (its last change: 28 October 2026): canvas 1024 × 1024, square, layered, cut by the system; the six looks; what to leave to the system. It gives no margins; it points to the templates for the grid.
- [Creating your app icon using Icon Composer](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer): export, groups, looks, adding the file to the project, the flat version for older systems. [Icon Composer](https://developer.apple.com/icon-composer/): what it runs on.
- [Configuring your app icon using an asset catalog](https://developer.apple.com/documentation/xcode/configuring-your-app-icon): a picture for each size on macOS; dark and tinted ones only on iPhone and iPad.
- [HIG, The menu bar](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar): 24 pt high, black and clear only for extras. [HIG, Icons](https://developer.apple.com/design/human-interface-guidelines/icons): weight, optical centring, vector files.
- [Say hello to the new look of app icons](https://developer.apple.com/videos/play/wwdc2025/220/) and [Create icons with Icon Composer](https://developer.apple.com/videos/play/wwdc2025/361/), WWDC25: fewer and bolder shapes; where the tint goes; Mono turns to greys by itself, one part white.
- 824, 100, 185.4 and the shadow: Apple's developer forum, [761179](https://developer.apple.com/forums/thread/761179) and [670578](https://developer.apple.com/forums/thread/670578). Radius 214 on 824 for macOS 26, and the system's own icons on the 824 grid: [measured by others](https://github.com/NousResearch/hermes-agent/pull/122976).
