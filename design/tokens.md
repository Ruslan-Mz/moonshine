---
title: Design tokens
status: draft-1
date: 2026-10-01
---

# Tokens (draft-1)

The machine-readable source is `tokens.json`. This page explains the roles.

## Colour roles

| Token               | Light               | Dark                  | Use                                                                                                                                    | SwiftUI                                                                                                  |
| ------------------- | ------------------- | --------------------- | -------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| text                | #1D1D1F             | #EDEDF0               | primary text                                                                                                                           | `.primary`                                                                                               |
| secondary           | #5F5F67             | #A6A6AD               | subtitles, metadata                                                                                                                    | `Tokens.secondary` on Horizons; elsewhere `.secondary` for now                                           |
| tertiary            | #74747C             | #8D8D95               | captions, column headers, hints                                                                                                        | `Tokens.tertiary` on Horizons, with Increase Contrast `secondary`'s value; elsewhere `.tertiary` for now |
| accent              | #0A64D8             | #5A9DFF               | selection, today marker, links                                                                                                         | `Color.accentColor`                                                                                      |
| selection           | accent 8 %          | accent 16 %           | selected row background                                                                                                                | `.listRowBackground`                                                                                     |
| dueText / dueFill   | #8A4B00 on #FFEFD6  | #FFC266 on amber 15 % | **real due dates only**; exception (owner, 2026-10-27; ADR-0020): a strong quota's time state and short period                         | asset `DueText`, `DueFill`                                                                               |
| rhythm              | #2F68C8             | #5E92EE               | repeated sessions series                                                                                                               | asset `Rhythm`                                                                                           |
| progress            | #14917A             | #3FA690               | one-off tasks done series                                                                                                              | asset `Progress`                                                                                         |
| paused              | #8E8E95             | #7E7E86               | paused line text                                                                                                                       | `.secondary` is acceptable                                                                               |
| doneText            | #9A9AA2             | #7E7E86               | completed task title (+ strikethrough)                                                                                                 | `.tertiary`                                                                                              |
| forecastBand / Line | blue 16 % / #2F68C8 | blue 22 % / #5E92EE   | p10–p90 band, p50                                                                                                                      | asset                                                                                                    |
| loadSegment / Alt   | #C9D3E6 / #B4C1DA   | #4A5468 / #596378     | stacked weekly load (one hue, two steps)                                                                                               | asset                                                                                                    |
| workSegment         | #8C9FC2             | #8291AF               | tracked time on work lines (draft-5): the day balance, tracked blocks, the week table's Work row; with loadSegment for everything else | asset `WorkSegment`                                                                                      |
| workSegmentText     | #1D2A44             | #16213A               | label text on a workSegment block (draft-5); 5.3:1 and 5.0:1                                                                           | asset `WorkSegmentText`                                                                                  |
| hoursMark           | #7F93B9             | #8291AF               | the marks of logged hours in Line detail and on Lines, 3.1:1 on the window (owner, 2026-12-24; a token of its own, owner 2026-12-25)   | asset `HoursMark`                                                                                        |
| segText             | #1D2A44             | #EDEDF0               | label text on loadSegment blocks (draft-5; the canvas `segText`)                                                                       | asset                                                                                                    |
| hatch               | black 22 %          | white 22 %            | 1 pt hatching for not tracked time and its swatch (draft-5); Not tracked in Lines' band and beside it                                  | asset                                                                                                    |
| track               | black 5 %           | white 7 %             | backdrop of a running period: the current week, today's column (draft-5); what is left of a week in progress in Lines' band            | asset                                                                                                    |
| veil                | #E3E3E8             | #3A3A40               | the bars that stand for text while everything is hidden (`private-mode.md`)                                                            | asset `Veil`                                                                                             |
| field / fieldBorder | black 4.5 % / 12 %  | white 7 % / 12 %      | text fields, the TimerButton and small round buttons (draft-5)                                                                         | `.quaternary` fill + `.separator`                                                                        |
| cell                | #FFFFFF             | #1C1C1E               | iPhone grouped cells and tiles (draft-5)                                                                                               | `secondarySystemGroupedBackground`                                                                       |
| futureBadge         | #5B3FA8             | #B9A6F0               | "Future · phase 2–3" marker in mockups only                                                                                            | not shipped                                                                                              |

`workSegment` (draft-5) is a third step of the load hue, not a new hue: against `loadSegment` it is 1.8:1 in light mode and 2.4:1 in dark, so work and everything else are never told apart by fill alone; the legend, the labels and the 1 pt gaps carry it. Label text on it meets 4.5:1 (`workSegmentText`).

Uses added by the design rounds of 2026-12-24: `loadSegment / Alt` in Week's strip, for logged hours (solid) and estimates (55 %), and in Line detail for what a chosen activity leaves of the week; `workSegment` as the outline of an estimate in Week's strip; `hoursMark` for a line's hours and its activities in Line detail and on Lines (`lines-2.md`), a token of its own, while `workSegment` stays as it is wherever it is a filled block with a label (owner, 2026-12-25, replacing the line-activities round's wording); `hatch` as a solid fill for events in Week's strip; `track` for the running column through Line detail's rows too; `doneText` also as the fill of a done task's check on Today.

Rhythm and progress were checked with the dataviz palette validator: lightness band, chroma floor, separation under colour-blindness (ΔE ≥ 16) and contrast against the surface, in both modes. Don't swap them for grey: grey failed the chroma check.

Amber vs. red: amber was chosen so that urgency reads as "attention" rather than "failure". Always pair it with the clock symbol and the text "Due …".

**The app icon's colours are not tokens** (`screens/app-icon.md` § Colours). Nothing in the window uses them. Two of its values are those of `workSegment` and `workSegmentText` in light mode, on purpose; they are written out in the icon's files, so a change of the token does not change the icon.

## Type scale (SF Pro)

| Role           | Size / weight                                                              | Where                                                                                                   |
| -------------- | -------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| windowTitle    | 19 bold                                                                    | toolbar title                                                                                           |
| screenHeader   | 24 bold                                                                    | Line detail name                                                                                        |
| bigNumber      | 30–32 bold, monospaced digits                                              | metric cards, forecast p50                                                                              |
| sectionHeader  | 14 semibold                                                                | line group headers, card titles                                                                         |
| taskTitle      | 13.5 regular                                                               | task rows                                                                                               |
| body           | 13                                                                         | default                                                                                                 |
| meta           | 12                                                                         | estimates, summaries                                                                                    |
| caption        | 11                                                                         | column headers, legends, hints                                                                          |
| mainThingTitle | 17 semibold, up to two lines                                               | the main thing he has agreed on: the largest text under Today's toolbar (`coach.md`)                    |
| topThreeTitle  | 15 semibold; 15 medium beside a main thing                                 | the titles of Top 3 on Today: without a main thing the largest text under the toolbar (`today-wide.md`) |
| question       | 17 semibold in the small window, 15 on Today                               | the coach's question                                                                                    |
| agreedTime     | 12 medium, `text`, monospaced digits                                       | the time of an agreement, wherever it stands                                                            |
| horizonPhrase  | 14–36, light for the far ones when the highest is 22 or more, else regular | the ladder of Horizons; the sizes in between by one ratio (`horizons.md` § The ladder)                  |
| horizonDate    | 11.5 medium `secondary`, what follows regular `tertiary`                   | the names of the rungs and the two heads of the rows                                                    |
| mono           | SF Mono 11.5                                                               | note frontmatter, file paths                                                                            |

An agreed time (ink) is `text`, a planned one (pencil) `checkboxStroke` and `secondary`: no colour of their own (`coach.md`).

On Today, since `today-wide.md`, `sectionHeader` is 13 semibold and `taskTitle` 13, the table's own size.

**Stepping back:** what a chosen thing doesn't touch stands at 30 % opacity, 50 % with Increase Contrast, in 0.15 s (Today, Horizons). It is still read by VoiceOver.

Numbers in tables and metrics use `.monospacedDigit()`.

## Sizes

Sidebar 236 · toolbar 56 · status bar 28 · task row 28 · group header 30 · column header 26 · checkbox 16 (circle) · Lines row 46 (28 from `lines-2.md`) · radii: chip 5, badge 4, card 10–12, sheet or palette 14.
