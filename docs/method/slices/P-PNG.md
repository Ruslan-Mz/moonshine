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

| Head  | Net | Added | Removed |
| ----- | --- | ----- | ------- |
| first | 110 | 131   | 21      |

First head, against `main`: `scripts/guard/commit-scan.mjs` +123 −12, `scripts/guard/binary-allowlist.txt` +3 −6, `scripts/guard/plain-rules.mjs` +3 −2, `scripts/guard/pre-push.mjs` +2 −1. That is 0.81 × the raw estimate of 135.

Not counted:

- docs: `README.md` +5 −1 and `docs/specs/phase-1-see.md` +12 −1;
- tests: `scripts/pre-push.test.mjs` +169 −3, `scripts/guard-scan.test.mjs` +15 −1, `scripts/plain-rules.test.mjs` +11 −1, and the PNG builders in `scripts/guard-fixture.mjs` +37;
- this file.

## Method log

| Column          | Value                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Date            | 2026-12-19                                                                                                                                                                                                                                                                                                                                                                                                                                |
| Agent           | Claude Code (Opus 5.5); 1 plan-critic subagent                                                                                                                                                                                                                                                                                                                                                                                            |
| Prompts         | 2 (the start; the decisions)                                                                                                                                                                                                                                                                                                                                                                                                              |
| Δ lines         | 110 net production at the first head (+131 −21); tests +232 −5; docs +17 −2                                                                                                                                                                                                                                                                                                                                                               |
| Accepted as-is  | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| Review findings | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| Owner time      | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| Wall time       | n/a                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| Tokens / cost   | plan-critic 186,184 subagent tokens; session n/a                                                                                                                                                                                                                                                                                                                                                                                          |
| Notes           | 2026-12-19. **The critic** (needs the owner; 5 author findings, all taken): the `DOCS-` id's n/a rule, which made the id `P-PNG`; the merge test that could never reach the check; three statements made false; the mode passed through; chunk names printed only when registered. **Red** against a stub `pngProblem`: 66 of 1003 tests failed, all on assertions (`ERR_ASSERTION`), and `row.link != title` already passed, as planned. |
