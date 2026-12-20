---
slice: P-PNG
kind: process
class: risky
estimate: 135
factor: 0.82
at: 2585a82de3b805cd5091702db46c7efca76c2af1
---

# P-PNG — a checked PNG under `docs/assets/` needs no allowlist line

PR 1 of DOCS-README-2 (`docs/specs/phase-1-see.md`, PUB; architect's start of 2026-12-19, plan `Claude outputs/next/docs-readme-2a-plan.md` revision 2, decisions `Claude outputs/next/p-png-decisions.md`).

- **The PNG check** (`scripts/guard/commit-scan.mjs`, shared by the pre-push hook, CI's `guard` and the scan of `gh-post merge`):
  - **What passes.** A path under `docs/assets/` ending in `.png` passes without an allowlist line if and only if all of these hold:
    - it is a regular file (mode `100644`) of at most 2 MB;
    - it is a well-formed PNG;
    - its chunks are only IHDR, PLTE, sRGB, gAMA, cHRM, IDAT and IEND.
  - **What is scanned.** Only an accepted PNG's name is scanned, as for an allowlisted file.
  - **What is refused, with its reason.** Any other chunk (iCCP included, owner Q1), a bad CRC, data after IEND, a bad order or length, or another mode. A reason prints a chunk type only when it is a registered PNG name.
  - **Other files.** Another binary under `docs/assets/` reads `binary data (under docs/assets/ only a PNG passes)`. A text file there is scanned as text (owner Q3).
- **The allowlist** loses the five README paths. All five pass the check (a test reads them).
- **`plain-rules.mjs`**: `\.link\s*=(?!=)`, so a comparison (`$0.link ==`, R1-Yd's false positive) is no longer a URL token.
- **README § Status**: the quarterly and year review is built; "Next:" is Log by text, then the timer.
- **Not changed**:
  - `CLAUDE.md` § Guard waits for the next PR that touches `CLAUDE.md` (owner, PR #99).
  - `gh-post merge` never reaches the PNG check for a PR with a PNG, because the class check comes first (`merge.mjs`) and a binary or a `docs/assets/` path is risky (`plain-rules.mjs`).

The factor at the branch point, as `node scripts/method/slices.mjs --at 2585a82de3b805cd5091702db46c7efca76c2af1` prints it, is 0.82: R1-Yd 0.59, U-7 0.64, R1-Yc 1.12, R1c 1.11, R1-Yb 0.82. Estimate ~135 × 0.82 ≈ 111, far under the risky limit. A process slice: excluded from the median.

## Heads

| Head              | Net | Added | Removed |
| ----------------- | --- | ----- | ------- |
| first             | 110 | 131   | 21      |
| round-1           | 115 | 136   | 21      |
| round-1 decisions | 153 | 174   | 21      |
| final             | 156 | 177   | 21      |

Final head, against `main`: `scripts/guard/commit-scan.mjs` +169 −12. A post-review change, not reviewed by a round (architect, 2026-12-20, after reading `Claude outputs/next/pr109-fix.diff`): the inflated size IHDR implies is bounded at 64 MB, checked before inflating (`an image above 64 MB of pixel data`), since 8192 pixels on a side alone allowed ~537 MB (16-bit RGBA); +4 −1 against the decisions head. Red first: 3 new cases failed on assertions, then green (1403 pass, 0 fail, 48 skipped). Not counted: tests +6 (`pre-push.test.mjs`: three refused cases and an accepted one of exactly 64 MB); the spec item +1 −1.

Decisions head, against `main`: `scripts/guard/commit-scan.mjs` +166 −12. The owner's fix (b) for finding 1 adds 38 net (+43 −5 against the round-1 head): IDAT's data inflates to exactly the size IHDR implies (Adam7 included) under the bound of 8192 pixels on a side, with the output stopped at that size plus one byte. Red first: 11 new cases failed on assertions, then green. Not counted: tests +65 −15 (`pre-push.test.mjs` +35 −9: real zlib IDATs, the 2 MB case built from stored blocks, 11 refused cases and two accepted ones; `guard-fixture.mjs` +29 −1: `idat()` deflates, `storedZlib()`; `guard-scan.test.mjs` +1 −1); the spec item +4 −3.

Round-1 head, against `main`: `scripts/guard/commit-scan.mjs` +128 −12. Round 1's fixes add 5 net: a palette image's PLTE is bounded by its bit depth (finding 2), and the hint names `.png` (finding 4). Not counted: tests +16 (`pre-push.test.mjs`: four IHDR cases, five PLTE cases, the hint's absence outside `docs/assets/`, `.PNG`; `plain-rules.test.mjs`: a comment); the spec's H1b pointer (+1 −1).

First head, against `main`: `scripts/guard/commit-scan.mjs` +123 −12, `scripts/guard/binary-allowlist.txt` +3 −6, `scripts/guard/plain-rules.mjs` +3 −2, `scripts/guard/pre-push.mjs` +2 −1. That is 0.81 × the raw estimate of 135.

Not counted:

- docs: `README.md` +5 −1 and `docs/specs/phase-1-see.md` +12 −1;
- tests: `scripts/pre-push.test.mjs` +169 −3, `scripts/guard-scan.test.mjs` +15 −1, `scripts/plain-rules.test.mjs` +11 −1, and the PNG builders in `scripts/guard-fixture.mjs` +37;
- this file.

## Review

| Round | Mode | High | Medium | Low | Owner |
| ----- | ---- | ---- | ------ | --- | ----- |
| 1     | deep | 0    | 0      | 8   | 1     |

Round 1 (headless, `deep`, at 393e369): 12 reported, merged into 8 Lows; nothing went to a verifier.

- The owner's Low (finding 1): the stated leftover risk is narrower than the code's, because IDAT is never checked to be zlib, so an accepted PNG can carry about 2 MB of any bytes. The owner decided fix (b) (`Claude outputs/next/pr109-round1.md`, 2026-12-20): IDAT is inflated under a hard bound, and only data of exactly IHDR's size passes. Done at the decisions head; the architect reads `Claude outputs/next/pr109-fix.diff` before the owner merges.
- The seven author Lows are fixed or answered:
  - 2, PLTE bounded by the bit depth: fixed;
  - 3, H1b's A1 sentence in the spec: a dated pointer;
  - 4, the hint on `.PNG`: it now names `.png`;
  - 5–7, missing tests: added;
  - 8, the `!=` case never tested `(?!=)`: labelled a regression guard.

No round 2: risky, and no High (the decisions file). The final head's 64 MB bound is a post-review change the architect asked for with no new round (2026-12-20).

## Method log

| Column          | Value                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-19                                                                                                                                                                                                                                                                                                                                                                                                                                |
| Agent           | Claude Code (Opus 5.5); 1 plan-critic subagent                                                                                                                                                                                                                                                                                                                                                                                            |
| Prompts         | 4 (the start; the plan's decisions; round 1's decision; the architect's 64 MB bound)                                                                                                                                                                                                                                                                                                                                                      |
| Δ lines         | 110 net production at the first head (+131 −21); 153 at the decisions head (+174 −21); 156 at the final head (+177 −21); tests at the first head +232 −5; docs +17 −2                                                                                                                                                                                                                                                                     |
| Accepted as-is  | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| Review findings | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| Owner time      | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| Wall time       | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| Tokens / cost   | plan-critic 186,184 subagent tokens; session n/a                                                                                                                                                                                                                                                                                                                                                                                          |
| Notes           | 2026-12-19. **The critic** (needs the owner; 5 author findings, all taken): the `DOCS-` id's n/a rule, which made the id `P-PNG`; the merge test that could never reach the check; three statements made false; the mode passed through; chunk names printed only when registered. **Red** against a stub `pngProblem`: 66 of 1003 tests failed, all on assertions (`ERR_ASSERTION`), and `row.link != title` already passed, as planned. |
