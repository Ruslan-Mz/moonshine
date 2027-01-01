// Tests for the plain/risky rule of gh-post merge (scripts/guard/plain-rules.mjs), on throwaway
// repositories: node --test scripts/plain-rules.test.mjs
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { test } from "node:test";
import { environment, ok } from "./guard-fixture.mjs";
import { changedLines, classify, readChanges } from "./guard/plain-rules.mjs";

const today = "Apps/Mac/Sources/Today/TodayView.swift";
const todayText = [
  "import SwiftUI",
  "",
  "struct TodayView: View {",
  "  var body: some View {",
  '    TableColumn("Task") { row in Text(row.title) }',
  "    Button(\"Remove\") {",
  "      removal.approve()",
  "    }",
  "    Text(\"one\")",
  "    Text(\"two\")",
  "    Text(\"three\")",
  "    Text(\"four\")",
  "  }",
  "}",
  "",
].join("\n");

const spec = "docs/specs/phase-1-see.md";
const specText = ["# Phase 1", "", "- [ ] **S4-2 — Lines**", "  - [ ] the live checks", "- [ ] **S5**", ""].join("\n");

/// A repository whose first commit holds `base`, and whose second applies `head` (a path to text,
/// or null to delete), with `setUp(work)` run before the second commit. Returns the git function the
/// rules take, the two commits and the repository.
function twoCommits(base, head, setUp = () => {}) {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "plain-")));
  const work = { root, home: root, env: {}, cwd: join(root, "work") };
  ok({ ...work, cwd: root }, "init", "-q", work.cwd);
  const write = (files) => {
    for (const [path, text] of Object.entries(files)) {
      const full = join(work.cwd, path);
      if (text === null) {
        rmSync(full);
      } else {
        mkdirSync(dirname(full), { recursive: true });
        writeFileSync(full, text);
      }
    }
  };
  write({ "README.md": "hello\n", [today]: todayText, [spec]: specText, ...base });
  ok(work, "add", "-A");
  ok(work, "commit", "-q", "-m", "base");
  const from = ok(work, "rev-parse", "HEAD").trim();
  write(head);
  setUp(work);
  ok(work, "add", "-A");
  ok(work, "commit", "-q", "--allow-empty", "-m", "head");
  const to = ok(work, "rev-parse", "HEAD").trim();
  const git = (args, options = {}) => {
    const result = spawnSync("git", args, {
      cwd: work.cwd,
      env: environment(work.home),
      encoding: "utf8",
      maxBuffer: 1 << 30,
      ...options,
    });
    assert.equal(result.status, 0, `git ${args.join(" ")}\n${result.stderr}`);
    return result.stdout;
  };
  return { git, from, to, work };
}

function judge(base, head, setUp) {
  if (inMemory(base, head, setUp)) return classify(addedChanges(head), []);
  const { git, from, to } = twoCommits(base, head, setUp);
  return classify(readChanges(git, from, to), []);
}

// P-SP (owner, 2026-12-10): about 800 table cases only add text files to the empty base. Under the
// sandbox each git process costs about 55 ms, and the file took 630 s; such a case is built in
// memory in readChanges' shape instead, and the parity test below holds the two equal.
const baseFiles = new Set(["README.md", today, spec].map((path) => path.toLowerCase()));

/// Whether `readChanges` on this case is the in-memory `addedChanges(head)`: new text files only, on
/// the empty base, with no setUp, no NUL (git's binary test), an ASCII path (no Unicode form for
/// git to change) whose segments git keeps as they are (no empty, `.` or `..` segment, no `.git`
/// folder, and no `.gitattributes`, `.gitignore` or `.gitmodules`, which change what git adds or
/// how it diffs), and no two paths, nor a path and a base file, that differ only in case, which
/// macOS stores as one file (PR #93 round 1).
function inMemory(base, head, setUp) {
  if (Object.keys(base).length !== 0 || setUp !== undefined) return false;
  const gitNames = new Set([".git", ".gitattributes", ".gitignore", ".gitmodules"]);
  const folded = new Set();
  return Object.entries(head).every(([path, text]) => {
    const lower = path.toLowerCase();
    if (folded.has(lower) || baseFiles.has(lower)) return false;
    folded.add(lower);
    return (
      typeof text === "string" &&
      !text.includes("\0") &&
      /^[\x21-\x7e]+$/.test(path) &&
      lower.split("/").every((segment) => segment !== "" && segment !== "." && segment !== ".." && !gitNames.has(segment))
    );
  });
}

/// The changes git reports for `head`'s new text files: paths in byte order, as `diff-tree -r`
/// lists them, and each file's lines split on "\n" only, as `readChanges` splits the patch; an empty
/// file has no hunk.
function addedChanges(head) {
  return Object.keys(head)
    .sort((a, b) => (a < b ? -1 : a > b ? 1 : 0))
    .map((path) => {
      const lines = head[path].split("\n");
      if (lines.at(-1) === "") lines.pop();
      const hunks = lines.length === 0 ? [] : [lines.map((text) => ({ kind: "+", text }))];
      return { path, oldMode: "000000", newMode: "100644", status: "A", binary: false, added: lines.length, removed: 0, hunks };
    });
}

// The sample is chosen by shape (P-SP, the plan's critic): a carriage return inside a line, an empty
// file, a multi-line row, no final newline, several files in one head (git's order), and one row of
// each table that takes the in-memory path.
const paritySample = [
  { "Apps/Mac/Sources/Today/Probe.swift": "let a = 1\rimport Security\n" },
  { "Apps/Mac/Sources/Today/Probe.swift": "// c\rimport Security\n" },
  { "Apps/Mac/Sources/Today/Probe.swift": "let a = 1\r\nlet b = 2\r\n" },
  { "fixtures/.gitkeep": "" },
  { "Apps/Mac/Tests/ProbeTests.swift": "let group = world.task(\n  \"Group\", line: violin, estimate: 40)\n" },
  { "Apps/Mac/Sources/Today/Probe.swift": "let a = 1\nlet b = 2" },
  { "fixtures/a/x.md": "a\n", "fixtures/a.b/x.md": "b\n", "fixtures/a-b.md": "c\n", "design/z.md": "\n\n" },
  { "Apps/Mac/Sources/Today/TodayRail.swift": "import SwiftUI\n\nlet width = 12\n" },
  { "Apps/Mac/Resources/Localizable.xcstrings": '{ "strings": {} }\n' },
  { ".github/workflows/ci.yml": "x\n" },
  { "Apps/Mac/Sources/Today/Probe.swift": "let id = item.task.id\n" },
  { "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift": "  typealias X = Task\n" },
  { "Apps/Mac/Tests/ProbeTests.swift": "@Test func a() async throws {\n  await model.load()\n  model.start()\n}\n" },
];

test("P-SP: a case built in memory is what git reports, shape by shape", () => {
  for (const head of paritySample) {
    assert.ok(inMemory({}, head), `not an in-memory case: ${Object.keys(head).join(", ")}`);
    const { git, from, to } = twoCommits({}, head);
    assert.deepEqual(addedChanges(head), readChanges(git, from, to), Object.keys(head).join(", "));
  }
});

test("P-SP: binary, base-file, Unicode, attribute and setUp cases keep git", () => {
  assert.equal(inMemory({}, { "fixtures/data.json": Buffer.from([0, 1]) }), false);
  assert.equal(inMemory({}, { "fixtures/a.md": "a\0b\n" }), false);
  assert.equal(inMemory({}, { [today]: "let a = 1\n" }), false);
  assert.equal(inMemory({}, { "fixtures/é.md": "a\n" }), false);
  assert.equal(inMemory({}, { "fixtures/a/.gitattributes": "x\n" }), false);
  assert.equal(inMemory({ "fixtures/a.md": "a\n" }, { "fixtures/b.md": "b\n" }), false);
  assert.equal(inMemory({}, { "fixtures/a.md": "a\n" }, () => {}), false);
  assert.equal(inMemory({}, { "fixtures/a.md": null }), false);
  // PR #93 round 1: paths git normalises, drops or reads as config keep git.
  for (const path of [
    "fixtures/../docs/VISION.md",
    "fixtures/./a.md",
    "fixtures//a.md",
    "/fixtures/a.md",
    "fixtures/a.md/",
    "fixtures/.git/config",
    "fixtures/.GIT/x.md",
    "fixtures/a/.gitignore",
    "fixtures/a/.GitIgnore",
    "readme.md",
    "Apps/Mac/Sources/Today/todayview.swift",
  ]) {
    assert.equal(inMemory({}, { [path]: "a\n" }), false, path);
  }
  // P-SP2 (PR #93 round 1's gap): two head paths that differ only in case, which macOS stores as one.
  assert.equal(inMemory({}, { "fixtures/A.md": "a\n", "fixtures/a.md": "b\n" }), false);
});

function plain(base, head, setUp) {
  const result = judge(base, head, setUp);
  assert.equal(result.plain, true, `expected plain, got: ${result.reasons.join("; ")}`);
}

function risky(base, head, expected, setUp) {
  const result = judge(base, head, setUp);
  assert.equal(result.plain, false, "expected risky");
  assert.ok(
    result.reasons.some((reason) => reason.includes(expected)),
    `missing "${expected}" in: ${result.reasons.join("; ")}`,
  );
  return result;
}

// PR #86 round 1 (owner): a PR's own new slice file is plain; a change to a merged one is a
// correction, which the owner sees: risky, edited, deleted or renamed.
test("a changed or deleted slice file is risky; a new one is plain", () => {
  const merged = { "docs/method/slices/U-9.md": "---\nslice: U-9\n---\n" };
  plain(merged, { "docs/method/slices/P2-X3.md": "---\nslice: P2-X3\n---\n" });
  risky(merged, { "docs/method/slices/U-9.md": "---\nslice: U-9\nestimate: 2\n---\n" }, 'a merged slice file changed or deleted: "docs/method/slices/U-9.md"');
  risky(merged, { "docs/method/slices/U-9.md": null }, 'a merged slice file changed or deleted: "docs/method/slices/U-9.md"');
  risky(merged, { "docs/method/slices/U-9.md": null, "docs/method/slices/U-8.md": "---\nslice: U-9\n---\n" }, 'a merged slice file changed or deleted: "docs/method/slices/U-9.md"');
});

for (const path of [
  "Apps/Mac/Sources/Today/TodayRail.swift",
  "Apps/Mac/Sources/Lines/LinesView.swift",
  "Apps/Mac/Sources/Week/WeekView.swift",
  "Apps/Mac/Sources/Palette/Palette.swift",
  "Apps/Mac/Sources/RootView.swift",
  "Apps/Mac/Sources/Tokens.swift",
  "Apps/Mac/Tests/TodayScreenTests.swift",
  "MoonShineCore/Tests/MoonShineCoreTests/StatsTests.swift",
  // P-GQ (owner, 2026-11-30): Core is plain by placement, in Derived/ only.
  "MoonShineCore/Sources/MoonShineCore/Derived/Overview.swift",
  "MoonShineCore/Sources/MoonShineCore/Derived/Stats.swift",
  "MoonShineCore/Sources/MoonShineCore/Derived/Trace.swift",
  "MoonShineCore/Sources/MoonShineCore/Derived/HoursLedger.swift",
  "MoonShineCore/Sources/MoonShineCore/Derived/New.swift",
  "MoonShineCore/Sources/MoonShineFixtures/DemoData.swift",
]) {
  test(`a new plain file passes: ${path}`, () => plain({}, { [path]: "import SwiftUI\n\nlet width = 12\n" }));
}

for (const [path, text] of [
  ["Apps/Mac/Resources/Localizable.xcstrings", '{ "strings": {} }\n'],
  ["fixtures/vault/Lines/Health.md", "---\nstatus: active\n---\n"],
  ["docs/method/log/2026-11.md", "| row |\n"],
  ["docs/method/forecast.md", "The factor is 1.57.\n"],
  // P-ML: a PR's own slice file never makes it risky.
  ["docs/method/slices/P2-X3.md", "---\nslice: P2-X3\n---\n"],
  ["docs/specs/phase-3-x.md", "# Phase 3\n"],
  ["docs/specs/notes/deep/a.md", "a note\n"],
  ["fixtures/omnifocus.snapshot.json", "{}\n"],
  ["fixtures/a/b.yaml", "a: 1\n"],
  ["fixtures/a/b.yml", "a: 1\n"],
  ["fixtures/a/b.txt", "a\n"],
  ["fixtures/.gitkeep", ""],
  ["design/copy.md", "Words.\n"],
  ["design/screens/x.md", "A screen.\n"],
]) {
  test(`a plain non-Swift file passes: ${path}`, () => plain({}, { [path]: text }));
}

for (const path of [
  "Adapters/Sources/ObsidianAdapter/Vault.swift",
  "Apps/Mac/Sources/Live/LiveEnvironment.swift",
  "Apps/Mac/Sources/Settings/SettingsView.swift",
  "Apps/Mac/Sources/AppModel.swift",
  "Apps/Mac/Sources/Foo/Foo.swift",
  "Apps/Mac/Sources/Today/Nested/Deep.swift",
  "MoonShineCore/Sources/MoonShineCore/Services/New.swift",
  "MoonShineCore/Sources/MoonShineCore/Domain/Line.swift",
  // P-GQ: everything in Core outside Derived/ is risky by path, the old plain names included.
  "MoonShineCore/Sources/MoonShineCore/Services/Overview.swift",
  "MoonShineCore/Sources/MoonShineCore/Services/DayLoad.swift",
  "MoonShineCore/Sources/MoonShineCore/Domain/DeadlineRule.swift",
  // PR #83 round 1 (owner): Horizon feeds the vault date parser and stored keys; DayLoad's time
  // types are parsed from OmniFocus and stored.
  "MoonShineCore/Sources/MoonShineCore/Domain/Horizon.swift",
  "MoonShineCore/Sources/MoonShineCore/Ports/Probe.swift",
  "MoonShineCore/Sources/MoonShineCore/Probe.swift",
  "MoonShineCore/Sources/MoonShineCore/Derived/Nested/Deep.swift",
  "MoonShineCore/Sources/MoonShineCore/derived/Overview.swift",
  "MoonShineCore/Sources/MoonShineCore/Derived/notes.md",
  "Apps/Mac/Resources/InfoPlist.xcstrings",
  "design/mockups/today.html",
  "design/tokens.json",
  "design/screens/today.html",
  "docs/VISION.md",
  "docs/setup/github.md",
  "docs/spec.md",
  ".claude/agents/x.md",
  ".claude/skills/review-pr/SKILL.md",
  ".mcp.json",
  "CLAUDE.local.md",
  // P-HR: Claude Code's instructions under a plain folder stay risky, at any depth and in any case.
  "docs/specs/CLAUDE.md",
  "docs/specs/x/claude.local.md",
  "docs/specs/.claude/settings.json",
  "docs/specs/.Claude/x.md",
  "docs/specs/.mcp.json",
  "design/screens/CLAUDE.md",
  "design/.claude/agents/x.md",
  "docs/method/log.md",
  "docs/method/log/notes.md",
  // P-ML: only Markdown, one level deep, in the slices folder.
  "docs/method/slices/x/P2-X3.md",
  "docs/method/slices/P2-X3.txt",
  "docs/method/slices/CLAUDE.md",
  ".github/workflows/ci.yml",
  ".github/workflows/method.yml",
  "CLAUDE.md",
  "scripts/guard/merge.mjs",
  "project.yml",
  "MoonShineCore/Tests/MoonShineCoreTests/Data.json",
  // PR #63 round 1 (owner, 2026-11-17): only Markdown under docs/specs/, only data in fixtures/.
  "docs/specs/notes/a.txt",
  "docs/specs/.prettierrc.mjs",
  "docs/specs/prettier.config.js",
  "docs/specs/node_modules/x/index.js",
  "fixtures/run.sh",
  "fixtures/a/b.js",
  "fixtures/a/.gitkeep.sh",
  // A tool's config is risky wherever it sits, though its extension is data or Markdown.
  "fixtures/.prettierrc",
  "fixtures/.prettierrc.json",
  "fixtures/a/.prettierignore",
  "fixtures/prettier.config.json",
  "fixtures/.eslintrc.yml",
  "fixtures/eslint.config.json",
  "fixtures/package.json",
  "fixtures/a/package-lock.json",
  "fixtures/.npmrc",
  "fixtures/.nvmrc",
  "fixtures/tsconfig.json",
  "fixtures/a/tsconfig.base.json",
  "fixtures/jsconfig.json",
  "fixtures/.editorconfig",
  "fixtures/a/.gitattributes",
  "fixtures/.gitignore",
  "fixtures/node_modules/x/a.json",
  "fixtures/Package.JSON",
  "docs/specs/node_modules/a.md",
  "docs/specs/.prettierrc.md",
  "design/x/.eslintrc.md",
]) {
  test(`a risky path is risky: ${path}`, () => risky({}, { [path]: "x\n" }, "a path outside the plain list"));
}

test("a rename from a risky path is risky, though the new path is plain", () => {
  risky(
    { "Apps/Mac/Sources/Live/Old.swift": "let a = 1\n" },
    { "Apps/Mac/Sources/Live/Old.swift": null, "Apps/Mac/Sources/Today/Old.swift": "let a = 1\n" },
    '"Apps/Mac/Sources/Live/Old.swift"',
  );
});

test("deleting a plain file passes; deleting a risky one does not", () => {
  plain({ "Apps/Mac/Sources/Today/Gone.swift": "let a = 1\n" }, { "Apps/Mac/Sources/Today/Gone.swift": null });
  risky({ "Apps/Mac/Sources/Live/Gone.swift": "let a = 1\n" }, { "Apps/Mac/Sources/Live/Gone.swift": null }, "a path outside");
});

test("an executable mode is risky", () => {
  risky({}, { "fixtures/run.md": "echo\n" }, "a mode", (work) => chmodSync(join(work.cwd, "fixtures", "run.md"), 0o755));
});

test("a symbolic link is risky", () => {
  risky({}, {}, "a mode", (work) => {
    mkdirSync(join(work.cwd, "fixtures"), { recursive: true });
    symlinkSync("../README.md", join(work.cwd, "fixtures", "link.md"));
  });
});

test("a binary file is risky", () => {
  risky({}, { "fixtures/data.json": Buffer.from([0, 1, 2, 0, 3]) }, "binary");
});

test("a Prettier config next to a spec file is risky; the spec file alone is plain", () => {
  plain({}, { "docs/specs/x.md": "# X\n" });
  risky({}, { "docs/specs/x.md": "# X\n", "docs/specs/.prettierrc.mjs": "export default {};\n" }, '"docs/specs/.prettierrc.mjs"');
});

// P-HR (owner, 2026-11-16): a spec change of any kind is plain, so a plain PR can record an owner
// decision; a link, an executable, a binary file or a risky path beside it still is not.
test("ticking a spec box passes", () => {
  plain({}, { [spec]: specText.replace("- [ ] **S4-2", "- [x] **S4-2").replace("  - [ ] the live", "  - [x] the live") });
});

test("a tick plus a word, an unticked box, a new and a removed line in the spec pass", () => {
  plain({}, { [spec]: specText.replace("- [ ] **S4-2 — Lines**", "- [x] **S4-2 — Lines, done**") });
  plain({ [spec]: specText.replace("- [ ] **S5**", "- [x] **S5**") }, { [spec]: specText });
  plain({}, { [spec]: specText + "\nOwner, 2026-11-16: a decision.\n" });
  plain({}, { [spec]: specText.replace("- [ ] **S5**\n", "") });
});

test("a link or an executable under docs/specs is risky", () => {
  risky({}, { "docs/specs/run.md": "echo\n" }, "a mode", (work) => chmodSync(join(work.cwd, "docs", "specs", "run.md"), 0o755));
  risky({}, {}, "a mode", (work) => symlinkSync("../../README.md", join(work.cwd, "docs", "specs", "link.md")));
});

test("a binary file under design is risky", () => {
  risky({}, { "design/x.md": Buffer.from([0, 1, 2, 0, 3]) }, "binary");
});

test("a spec change next to a risky path is risky", () => {
  risky({}, { [spec]: specText + "More.\n", "scripts/x.mjs": "x\n" }, '"scripts/x.mjs"');
});

test("Task followed by a brace, added, is risky", () => {
  risky({}, { [today]: todayText.replace('    Text("two")', '    Task { await load() }') }, "concurrency");
});

test("Task.detached removed is risky", () => {
  risky(
    { [today]: todayText.replace('    Text("two")', "    Task.detached { }") },
    { [today]: todayText },
    "concurrency",
  );
});

test("a TableColumn named Task passes", () => {
  plain({}, { "Apps/Mac/Sources/Today/Columns.swift": 'TableColumn("Task") { row in Text(row.title) }\n' });
});

for (const [line, kind] of [
  ["Button(action: model.refresh) { }", "model action"],
  ["model.refresh()", "model action"],
  ["Link(destination: url) { }", "URL"],
  ["URLSession.shared.data(from: url)", "URL"],
  ["let data = try Data(contentsOfFile: path)", "storage"],
  ["let url = URL(filePath: path)", "storage"],
  ["let home = NSHomeDirectory()", "storage"],
  ["let p = Process()", "process"],
  ["let value = getenv(name)", "process"],
  ["_ = kill(pid, 9)", "process"],
  ["typealias Shell = Foo", "process"],
  ["@_silgen_name(\"x\") func x()", "process"],
  ["DispatchQueue.main.async { }", "concurrency"],
  ["actor Store { }", "concurrency"],
  [".task { }", "concurrency"],
  ["let ok = removal.canApprove", "line removal"],
  ["let hold = LineRemovalHold()", "line removal"],
  ["import EventKit", "an import"],
  ["@testable import ObsidianAdapter", "an import"],
  ["import struct Foundation.URL", "an import"],
  // P-AM3 (owner, 2026-11-25): statements only, wherever Swift may start one on the line.
  ["import EventKit // calendars", "an import"],
  ["public import Foundation", "an import"],
  ["package import Security", "an import"],
  ["internal import Security", "an import"],
  ["fileprivate import Security", "an import"],
  ["private import Security", "an import"],
  ["@_exported import SwiftUI", "an import"],
  ["@preconcurrency import Foundation", "an import"],
  ["@_spi(Private) import SwiftUI", "an import"],
  ["#if canImport(EventKit)", "an import"],
  ["let a = 1; import Security", "an import"],
  ["let a = 1\rimport Security", "an import"],
  ["// c\rimport Security", "an import"],
  ["/* x */ import Security", "an import"],
  ["public /* x */ import Security", "an import"],
  ["@preconcurrency", "concurrency"],
]) {
  test(`a risky token is risky: ${line}`, () => {
    risky({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` }, kind);
  });
}

for (const line of [
  "NavigationLink(value: item) { }",
  "let width = TodayColumns.taskMinimum",
  "@MainActor final class Probe { }",
  "let skill = 1",
  "import Charts",
  "import SwiftUI",
  "import SwiftUI // views",
  // The word in prose, as #70 hit it in RootView.swift (P-AM3).
  '  /// "not read yet", which would invite an import over a store that holds history.',
  "      // A failed first import names its kind; nothing named means Live could not be opened.",
  '    case .failure(.other): Text("The last import did not finish")',
  "@AppStorage(\"density\") var density = 0",
  "@SceneStorage(\"tab\") var tab = 0",
  "let selection = model.selection",
]) {
  test(`a harmless line passes: ${line}`, () => {
    plain({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` });
  });
}

test("a token on a context line next to a change is risky", () => {
  risky({}, { [today]: todayText.replace('    }\n    Text("one")', '    }\n    .keyboardShortcut("r")\n    Text("one")') }, "line removal");
});

test("a change far from a token passes", () => {
  plain({}, { [today]: todayText.replace('    Text("four")', '    Text("vier")') });
});

test("in a test file, async, await, .load( and .start( pass", () => {
  plain({}, { "Apps/Mac/Tests/ProbeTests.swift": "@Test func a() async throws {\n  await model.load()\n  model.start()\n}\n" });
});

test("in a test file, other model actions and tokens stay risky", () => {
  risky({}, { "Apps/Mac/Tests/ProbeTests.swift": "@Test func a() {\n  model.refresh()\n}\n" }, "model action");
  risky({}, { "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift": "let p = Process()\n" }, "process");
});

test("@testable import of the app or Core passes in a test file", () => {
  plain({}, { "Apps/Mac/Tests/ProbeTests.swift": "@testable import MoonShineMac\n@testable import MoonShineCore\nimport Testing\n" });
});

test("a reason names the path, never the line's text", () => {
  const result = risky({}, { "Apps/Mac/Sources/Today/Probe.swift": "let secretWord = Process()\n" }, "Probe.swift");
  assert.ok(result.reasons.every((reason) => !reason.includes("secretWord")), result.reasons.join("; "));
});

test("a global config with colour, a relative diff and no prefix changes nothing", () => {
  const { git, from, to, work } = twoCommits({}, { "Adapters/Sources/X.swift": "let a = 1\n", "Apps/Mac/Sources/Today/P.swift": "let p = Process()\n" });
  const config = join(work.root, "gitconfig");
  writeFileSync(config, "[color]\n\tui = always\n[diff]\n\trelative = true\n\tnoprefix = true\n");
  mkdirSync(join(work.cwd, "Apps", "Mac"), { recursive: true });
  const calls = [];
  const fromSubfolder = (args, options = {}) => {
    calls.push(args);
    return git(args, { cwd: join(work.cwd, "Apps", "Mac"), env: environment(work.home, { GIT_CONFIG_GLOBAL: config }), ...options });
  };
  const result = classify(readChanges(fromSubfolder, from, to), []);
  assert.equal(result.plain, false);
  assert.ok(result.reasons.some((reason) => reason.includes("Adapters/Sources/X.swift")), result.reasons.join("; "));
  assert.ok(result.reasons.some((reason) => reason.includes("process")), result.reasons.join("; "));
  // diff-tree is plumbing and ignores most of that config today; the flags keep it so.
  const diffs = calls.filter((args) => args[0] === "diff-tree");
  assert.equal(diffs.length, 4);
  for (const args of diffs) {
    for (const flag of ["--no-color", "--no-relative", "--no-ext-diff", "--no-textconv", "--no-renames"]) {
      if (flag === "--no-renames" && args.includes("-p")) continue;
      assert.ok(args.includes(flag), `${flag} missing in: ${args.join(" ")}`);
    }
  }
  for (const args of diffs.filter((call) => call.includes("-p"))) {
    for (const flag of ["--src-prefix=a/", "--dst-prefix=b/", "--text", "--unified=3"]) assert.ok(args.includes(flag), `${flag} missing`);
  }
});

test("a patch that does not match git's line counts stops", () => {
  const { git, from, to } = twoCommits({}, { "fixtures/a.md": "1\n2\n" });
  const padded = (args, options) => {
    const out = git(args, options);
    return args.includes("-p") ? out + "+3\n" : out;
  };
  assert.throws(() => readChanges(padded, from, to), /line counts/);
});

test("file lists that do not agree stop", () => {
  const { git, from, to } = twoCommits({}, { "fixtures/a.md": "1\n", "fixtures/b.md": "2\n" });
  const short = (args, options) => {
    const out = git(args, options);
    return args.includes("--numstat") ? out.split("\0").slice(1).join("\0") : out;
  };
  assert.throws(() => readChanges(short, from, to), /do not agree/);
});

test("classify needs the deny-list, and names a matching path by kind only", () => {
  const changes = [{ path: "Adapters/Mirelbrook.swift", status: "A", oldMode: "000000", newMode: "100644", binary: false, hunks: [] }];
  assert.throws(() => classify(changes), /deny-list/);
  const result = classify(changes, ["mirelbrook"]);
  assert.equal(result.plain, false);
  assert.ok(result.reasons.every((reason) => !/mirelbrook/i.test(reason)), result.reasons.join("; "));
  assert.ok(result.reasons.some((reason) => reason.includes("a file whose name matches")), result.reasons.join("; "));
});

for (const line of [
  "if from < span.start {",
  "let first = range.start",
  "Text(event.start, style: .time)",
  "let end = DateInterval(start: a, end: b).end",
  "let hours = day.load",
  "let selection = appModel.selection",
  "items.remove(at: 0)",
  "items.removeAll()",
  "let name = file.rename",
  "let id = Foundation.UUID()",
  "let done = job.executed",
  "items.truncateTail(2)",
]) {
  test(`a harmless member passes: ${line}`, () => {
    plain({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` });
  });
}

for (const [line, kind] of [
  ["Button(\"Go\", action: model.start)", "model action"],
  ["Button(\"Go\", action: appModel.load)", "model action"],
  ["appModel.refresh()", "model action"],
  ["model .load()", "model action"],
  ["feed.start()", "model action"],
  ["store.load ()", "model action"],
  [".onDrop(of: [.data], isTargeted: nil) { _ in true }", "drag, pasteboard or sharing"],
  [".dropDestination(for: Data.self) { items, _ in true }", "drag, pasteboard or sharing"],
  [".draggable(row.title)", "drag, pasteboard or sharing"],
  ["let provider = NSItemProvider(object: text)", "drag, pasteboard or sharing"],
  ["NSPasteboard.general.clearContents()", "drag, pasteboard or sharing"],
  ["let board = UIPasteboard.general", "drag, pasteboard or sharing"],
  ["ShareLink(item: url)", "drag, pasteboard or sharing"],
  ["let service = NSSharingService(named: .sendViaAirDrop)", "drag, pasteboard or sharing"],
  ["_ = execv(\"/bin/sh\", argv)", "process"],
  ["_ = execve(path, argv, envp)", "process"],
  ["_ = execlp(\"sh\", \"sh\")", "process"],
  ["_ = fexecve(fd, argv, envp)", "process"],
  ["let task = try NSUserUnixTask(url: script)", "process"],
  ["let task = try NSUserScriptTask(url: script)", "process"],
  ["let task = try NSUserAppleScriptTask(url: script)", "process"],
  ["let task = try NSUserAutomatorTask(url: script)", "process"],
  ["_ = unlink(path)", "storage"],
  ["_ = rename(from, to)", "storage"],
  ["_ = rmdir(path)", "storage"],
  ["_ = remove(path)", "storage"],
  ["Text(row.title).copyable([row.title])", "drag, pasteboard or sharing"],
  [".cuttable(for: String.self) { [row.title] }", "drag, pasteboard or sharing"],
  ["PasteButton(payloadType: String.self) { _ in }", "drag, pasteboard or sharing"],
  [".pasteDestination(for: String.self) { _ in }", "drag, pasteboard or sharing"],
  [".onPasteCommand(of: [.text]) { _ in }", "drag, pasteboard or sharing"],
  [".onCopyCommand { [] }", "drag, pasteboard or sharing"],
  [".onCutCommand { [] }", "drag, pasteboard or sharing"],
  [".onDrag { makeProvider(row) }", "drag, pasteboard or sharing"],
  [".exportableToServices { [row.title] }", "drag, pasteboard or sharing"],
  [".importableFromServices(for: String.self) { _ in true }", "drag, pasteboard or sharing"],
  [".importsItemProviders([.text]) { _ in true }", "drag, pasteboard or sharing"],
  ["_ = execvP(\"sh\", \"/bin\", argv)", "process"],
  ["_ = execvpe(file, argv, envp)", "process"],
  ["_ = unlinkat(AT_FDCWD, path, 0)", "storage"],
  ["_ = renameat(a, from, b, to)", "storage"],
  ["_ = renamex_np(from, to, 0)", "storage"],
  ["_ = renameatx_np(a, from, b, to, 0)", "storage"],
  ["_ = truncate(path, 0)", "storage"],
  ["_ = ftruncate(fd, 0)", "storage"],
  ["_ = creat(path, 0o644)", "storage"],
  ["_ = Foundation.unlink(path)", "storage"],
  ["_ = Foundation . rename(from, to)", "storage"],
  ["_ = Glibc.truncate(path, 0)", "storage"],
  ["_ = Foundation.kill(pid, SIGTERM)", "process"],
  ["_ = Foundation.open(path, O_RDONLY)", "process"],
  ["_ = Foundation.system(command)", "process"],
  ["AsyncImage(url: url)", "URL"],
  ["let image = NSImage(byReferencing: url)", "URL"],
  ["let type = Bundle.main.classNamed(name)", "process"],
  ["_ = object.perform(NSSelectorFromString(name))", "process"],
  ["let stream = InputStream(url: url)", "process"],
  ["let stream = OutputStream(toFileAtPath: path, append: false)", "process"],
  ["_ = Bundle(path: path)?.load()", "process"],
]) {
  test(`a risky token is risky: ${line}`, () => {
    risky({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` }, kind);
  });
}

test("in a test file, drag and pasteboard tokens stay risky, and import Synchronization too", () => {
  risky({}, { "Apps/Mac/Tests/ProbeTests.swift": "let board = NSPasteboard.general\n" }, "drag, pasteboard or sharing");
  risky({}, { "Apps/Mac/Tests/ProbeTests.swift": "import Synchronization\n" }, "an import");
  risky({}, { "Apps/Mac/Tests/ProbeTests.swift": "Text(title).copyable([title])\n" }, "drag, pasteboard or sharing");
  risky({}, { "Apps/Mac/Tests/ProbeTests.swift": "_ = Foundation.unlink(path)\n" }, "storage");
  risky({}, { "Apps/Mac/Tests/ProbeTests.swift": "let image = AsyncImage(url: url)\n" }, "URL");
  risky({}, { "Apps/Mac/Tests/ProbeTests.swift": "_ = Bundle(path: path)?.load()\n" }, "process");
  risky({}, { "Apps/Mac/Tests/ProbeTests.swift": "let stream = InputStream(url: url)\n" }, "process");
});

test("@testable import MoonShineFixtures passes in a test file", () => {
  plain({}, { "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift": "@testable import MoonShineFixtures\nimport Testing\n" });
});

// P-AM (owner, 2026-11-12 and 2026-11-15): `Sendable` in a one-line conformance list passes in every
// plain path; everything else that names `Sendable` stays risky.
const plainSwiftPaths = [
  "Apps/Mac/Sources/Today/Probe.swift",
  "Apps/Mac/Sources/Lines/Probe.swift",
  "MoonShineCore/Sources/MoonShineCore/Derived/Overview.swift",
  "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift",
  "Apps/Mac/Tests/ProbeTests.swift",
];

for (const line of [
  "public struct LineTier: Hashable, Sendable {",
  "public enum Kind: Hashable, Sendable, CaseIterable {",
  "extension Row: Sendable {}",
  "@MainActor final class Probe: Sendable {",
  "struct Row: Sendable { // checked by the compiler",
  "public protocol Reading: Sendable {",
]) {
  for (const path of plainSwiftPaths) {
    test(`a Sendable conformance passes: ${line} in ${path}`, () => plain({}, { [path]: `${line}\n` }));
  }
}

for (const [line, kind] of [
  ["final class Box: @unchecked Sendable {", "concurrency"],
  ["final class Box: NSObject, @unchecked Sendable {", "concurrency"],
  ["struct Box<T: Sendable>: Hashable {", "concurrency"],
  ["extension Box: Hashable where T: Sendable {}", "concurrency"],
  ["let run: @Sendable () -> Void", "concurrency"],
  ["let value: any Sendable", "concurrency"],
  ["func f(_ x: some Hashable & Sendable) {}", "concurrency"],
  ["struct Row: Swift.Sendable {", "concurrency"],
  ["actor Store: Sendable {}", "concurrency"],
  ["@_spi(Probe) public struct Row: Sendable {}", "concurrency"],
  ["@_frozen public struct Row: Sendable {}", "process"],
  ["struct Row: Sendable { let p = Process() }", "concurrency"],
  ["// Sendable because nothing mutates", "concurrency"],
  ["final class Decoder: JSONDecoder, Sendable {", "concurrency"],
  ["final class PushSource: ChangeSignalSource, Sendable {", "concurrency"],
]) {
  test(`a Sendable outside a conformance list stays risky: ${line}`, () => {
    risky({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` }, kind);
    risky({}, { "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift": `${line}\n` }, kind);
  });
}

test("a conformance check stays fast on a long line, and a line too long for it stays risky", () => {
  // The old pattern took about 5 s at 3,200 spaces and grew with the cube. The bound is far above a
  // working run and far below a broken one, so a slow runner cannot fail it (CLAUDE.md, "Pull requests").
  const lines = [
    `extension Row: Sendable${" ".repeat(10_000)}where T == Int {}`,
    `struct Row: ${"Hashable, ".repeat(2_000)}Sendable {`,
    `struct Row${" ".repeat(10_000)}: Sendable {`,
    `struct Row: Sendable${" ".repeat(10_000)}{`,
  ];
  for (const text of lines) {
    const started = performance.now();
    const result = classify([{ path: "Apps/Mac/Sources/Today/Probe.swift", oldMode: "000000", newMode: "100644", status: "A", binary: false, hunks: [[{ kind: "+", text }]] }], []);
    const took = performance.now() - started;
    console.log(`a ${text.length}-character declaration line: ${took.toFixed(1)} ms`);
    assert.ok(took < 2_000, `${took} ms`);
    assert.equal(result.plain, false);
  }
});

test("the import check stays fast on a long line, and a long line holding import stays risky", () => {
  // PR #71 round 1: an unbounded attribute argument made the statement match quadratic (about 10 s at
  // 192,000 characters). The bound is far above a working run and far below a broken one.
  for (const [text, plain] of [
    [";@a(".repeat(50_000), true],
    [`${";@a(".repeat(50_000)} import`, false],
    [`import SwiftUI // ${"x".repeat(1_000)}`, false],
  ]) {
    const started = performance.now();
    const result = classify([{ path: "Apps/Mac/Sources/Today/Probe.swift", oldMode: "000000", newMode: "100644", status: "A", binary: false, hunks: [[{ kind: "+", text }]] }], []);
    const took = performance.now() - started;
    console.log(`a ${text.length}-character line for the import check: ${took.toFixed(1)} ms`);
    assert.ok(took < 2_000, `${took} ms`);
    assert.equal(result.plain, plain);
    if (!plain) assert.ok(result.reasons.some((reason) => reason.includes("an import")), result.reasons.join("; "));
  }
});

test("a conformance list split over lines stays risky", () => {
  risky({}, { "Apps/Mac/Sources/Today/Probe.swift": "struct Row:\n  Hashable, Sendable {\n}\n" }, "concurrency");
});

test("dropping Sendable leaves every other token on the line", () => {
  risky({}, { "Apps/Mac/Sources/Today/Probe.swift": "struct LineRemovalRow: Hashable, Sendable {\n" }, "line removal");
});

// `.task` that cannot be SwiftUI's modifier passes: a property chain or an enum case pattern, and a
// call on a receiver of the rules' list, in its paths (owner, 2026-11-15 and 2026-11-16). The
// modifier takes its action unlabeled (`task(priority:_:)`), so every other `.task` stays risky.
for (const line of [
  "let id = item.task.id",
  "let titles = rows.map(\\.task.title)",
  "case .task(let task): Text(task.title)",
  "case let .task(row): Text(row.title)",
  "if case .task(let row) = item { }",
]) {
  for (const path of plainSwiftPaths) {
    test(`a .task that is not the modifier passes: ${line} in ${path}`, () => plain({}, { [path]: `${line}\n` }));
  }
}

const dayLoadTests = "MoonShineCore/Tests/MoonShineCoreTests/DayLoadTests.swift";
for (const [line, passes] of [
  ["TableRow(TodayTableRow.task(item))", ["Apps/Mac/Sources/Today/Probe.swift", "Apps/Mac/Tests/ProbeTests.swift"]],
  ['world.task("Etude", line: violin)', ["MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift", "Apps/Mac/Tests/ProbeTests.swift", dayLoadTests]],
  ["let group = world.task(\n  \"Group\", line: violin, estimate: 40)", ["MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift", "Apps/Mac/Tests/ProbeTests.swift", dayLoadTests]],
  ["let row = TestWorld.task(id: 1)", ["MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift", "Apps/Mac/Tests/ProbeTests.swift", dayLoadTests]],
  ["let over = R.load([event], tasks: [R.task(R.at(13, 45), estimate: 30)])", [dayLoadTests]],
  ["let task = RigaDay.task(RigaDay.at(10), estimate: 30)", [dayLoadTests]],
]) {
  for (const path of [...plainSwiftPaths, dayLoadTests]) {
    const expected = passes.includes(path) ? "passes" : "stays risky";
    test(`a .task on a listed receiver ${expected} in ${path}: ${line.split("\n")[0]}`, () => {
      if (passes.includes(path)) plain({}, { [path]: `${line}\n` });
      else risky({}, { [path]: `${line}\n` }, "concurrency");
    });
  }
}

for (const line of [
  ".task { }",
  ".task(reload)",
  "  .task(reload)",
  ".task({ work() })",
  "content.task(reload)",
  "case .view(let V): return V.task(reload)",
  "for Row in views { result.append(AnyView(Row.task(reload))) }",
  "view.task(store.pollForever)",
  'content.task("poll")',
  'huge.task("Big", line: .lifeOps, flagged: true, estimate: .max)',
  "self.world.task(reload)",
  "let row = R.task(reload)",
  ".task(id: model.selection) { }",
  ".task(priority: .low) { }",
  ".task(name: \"poll\") { }",
  "Text(title).task { }",
]) {
  test(`the .task modifier stays risky: ${line}`, () => {
    risky({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` }, "concurrency");
    risky({}, { "Apps/Mac/Tests/ProbeTests.swift": `${line}\n` }, "concurrency");
    risky({}, { "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift": `${line}\n` }, "concurrency");
  });
}

test("a multi-line .task( stays risky unless its receiver is listed", () => {
  for (const path of ["Apps/Mac/Tests/ProbeTests.swift", "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift"]) {
    risky({}, { [path]: "let hosted = content.task(\n  priority: .low) { reload() }\n" }, "concurrency");
    risky({}, { [path]: "Text(title).task(\n  id: key) { }\n" }, "concurrency");
    risky({}, { [path]: ".task(\n  id: key) { }\n" }, "concurrency");
  }
  risky({}, { "Apps/Mac/Sources/Today/Probe.swift": 'let row = world.task(\n  "Etude", line: violin)\n' }, "concurrency");
});

// `typealias X = Y` in a test file passes when `Y` is one name and no token needs text after it
// (owner, 2026-11-15). The names are read from the rules' own source: a capitalised name followed
// in a pattern by `\s` or `\(`, so a token added later keyed on a type name is covered here too.
const ruleSource = readFileSync(join(dirname(fileURLToPath(import.meta.url)), "guard", "plain-rules.mjs"), "utf8");
const namesNeedingText = [...new Set([...ruleSource.matchAll(/(?<![A-Za-z0-9_])([A-Z][A-Za-z0-9_]*)\\{1,2}(?:s\*|\()/g)].map((m) => m[1]))];

test("the rules name the type names whose tokens need text after them", () => {
  for (const name of ["Task", "Link", "Bundle", "URL"]) assert.ok(namesNeedingText.includes(name), `${name}: ${namesNeedingText.join(", ")}`);
});

for (const name of namesNeedingText) {
  test(`a typealias of ${name} stays risky in a test file`, () => {
    const result = judge({}, { "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift": `  typealias X = ${name}\n` });
    assert.equal(result.plain, false, `typealias X = ${name} computed plain`);
  });
}

for (const line of ["  typealias W = TestWorld", "typealias R = RigaDay", "  private typealias W = TestWorld // short"]) {
  test(`a typealias of one name passes in a test file: ${line}`, () => {
    plain({}, { "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift": `${line}\n` });
    plain({}, { "Apps/Mac/Tests/ProbeTests.swift": `${line}\n` });
  });
}

for (const [line, kind] of [
  ["typealias P = Process", "process"],
  ["typealias U = Foundation.URL", "process"],
  ["typealias Box<T> = Array<T>", "process"],
  ["typealias Pair = (Int, Int)", "process"],
  ["typealias Run = () -> Void", "process"],
]) {
  test(`a typealias stays risky in a test file: ${line}`, () => {
    risky({}, { "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift": `${line}\n` }, kind);
  });
}

test("a typealias stays risky outside test files", () => {
  risky({}, { "Apps/Mac/Sources/Today/Probe.swift": "typealias W = TestWorld\n" }, "process");
  risky({}, { "MoonShineCore/Sources/MoonShineCore/Derived/Overview.swift": "typealias W = TestWorld\n" }, "process");
});

test("a held line removal in a test file stays risky", () => {
  risky({}, { "Apps/Mac/Tests/ProbeTests.swift": "workspace.issues.append(.lineRemovalHeld([held.key]))\n" }, "line removal");
});

// Gaps added in passing (P-AM; owner, 2026-11-15), in sources and in tests.
for (const [line, kind] of [
  ["let lock = NSLock()", "concurrency"],
  ["let lock = NSRecursiveLock()", "concurrency"],
  ["let ready = NSCondition()", "concurrency"],
  ["let gate = NSConditionLock(condition: 0)", "concurrency"],
  ["_ = pthread_create(&thread, nil, body, nil)", "concurrency"],
  ["var lock = os_unfair_lock()", "concurrency"],
  ["MainActor.assumeIsolated { run() }", "concurrency"],
  ["func f(on a: isolated (any Actor)) {}", "concurrency"],
  ["@concurrent func work() async {}", "concurrency"],
  ["let link = NSXPCConnection(serviceName: name)", "process"],
  ["let peer = xpc_connection_create(name, nil)", "process"],
  ["let event = NSAppleEventDescriptor(eventClass: a, eventID: b, targetDescriptor: c, returnID: 0, transactionID: 0)", "process"],
  ["let manager = NSAppleEventManager.shared()", "process"],
  ["NSRunningApplication.current.terminate()", "process"],
  ["_ = setenv(name, value, 1)", "process"],
  ["_ = unsetenv(name)", "process"],
  ["_ = putenv(entry)", "process"],
  ["_ = chdir(path)", "process"],
  ["_ = mkdir(path, 0o700)", "storage"],
  ["_ = mkdirat(fd, path, 0o700)", "storage"],
  ["_ = symlink(target, path)", "storage"],
  ["_ = link(from, to)", "storage"],
  ["_ = chmod(path, 0o600)", "storage"],
  ["_ = fchmod(fd, 0o600)", "storage"],
  ["_ = copyfile(from, to, nil, 0)", "storage"],
  ["_ = clonefile(from, to, 0)", "storage"],
  ["_ = setxattr(path, name, value, size, 0, 0)", "storage"],
  ["_ = removexattr(path, name, 0)", "storage"],
  ["let fd = mkstemp(&template)", "storage"],
  ["let dir = mkdtemp(&template)", "storage"],
  ["let dir = opendir(path)", "storage"],
  ["let entry = readdir(dir)", "storage"],
  ["_ = scandir(path, &list, nil, nil)", "storage"],
  ["let walk = fts_open(paths, 0, nil)", "storage"],
  ["_ = realpath(path, nil)", "storage"],
  ["_ = Darwin.mkdir(path, 0o700)", "storage"],
  ["let wrapper = try FileWrapper(url: url)", "storage"],
  ["NSUbiquitousKeyValueStore.default.set(value, forKey: key)", "storage"],
  ["DocumentGroup(newDocument: Note()) { _ in EmptyView() }", "storage"],
  ["struct Note: FileDocument {", "storage"],
  ["final class Book: NSDocument {", "storage"],
  ["let service = NetService(domain: \"\", type: kind, name: name)", "URL"],
  ["Stream.getStreamsToHost(withName: host, port: 80, inputStream: &a, outputStream: &b)", "URL"],
  ["let connection = NSURLConnection(request: request, delegate: self)", "URL"],
  ["let activity = NSUserActivity(activityType: kind)", "drag, pasteboard or sharing"],
  [".userActivity(kind) { _ in }", "drag, pasteboard or sharing"],
  [".onContinueUserActivity(kind) { _ in }", "drag, pasteboard or sharing"],
  [".handlesExternalEvents(preferring: [], allowing: [\"*\"])", "drag, pasteboard or sharing"],
  // Round 1 (PR #59): the C-call siblings, sockets, selectors, file reads and markdown links.
  ["let fd = openat(AT_FDCWD, path, O_CREAT | O_WRONLY, 0o644)", "storage"],
  ["_ = fchdir(fd)", "process"],
  ["_ = chown(path, 0, 0)", "storage"],
  ["_ = lchown(path, 0, 0)", "storage"],
  ["_ = fchown(fd, 0, 0)", "storage"],
  ["_ = fchownat(fd, path, 0, 0, 0)", "storage"],
  ["_ = lchmod(path, 0o600)", "storage"],
  ["_ = mkfifo(path, 0o600)", "storage"],
  ["_ = mkfifoat(fd, path, 0o600)", "storage"],
  ["_ = mknod(path, 0o600, 0)", "storage"],
  ["let fd = mkostemp(&template, 0)", "storage"],
  ["let fd = mkostemps(&template, 4, 0)", "storage"],
  ["let dir = fdopendir(fd)", "storage"],
  ["_ = readdir_r(dir, &entry, &result)", "storage"],
  ["_ = nftw(path, visit, 8, 0)", "storage"],
  ["_ = ftw(path, visit, 8)", "storage"],
  ["_ = utimes(path, nil)", "storage"],
  ["_ = lutimes(path, nil)", "storage"],
  ["_ = futimens(fd, nil)", "storage"],
  ["_ = utimensat(fd, path, nil, 0)", "storage"],
  ["_ = fclonefileat(fd, dirfd, path, 0)", "storage"],
  ["CFStreamCreatePairWithSocketToHost(nil, host as CFString, 443, &readStream, &writeStream)", "URL"],
  ["var writeStream: Unmanaged<CFWriteStream>?", "URL"],
  ["_ = CFWriteStreamWrite(output, bytes, bytes.count)", "URL"],
  ["let read: Unmanaged<CFReadStream>? = nil", "URL"],
  ["let socket = CFSocketCreate(nil, 0, 0, 0, 0, nil, nil)", "URL"],
  ["let service = CFNetServiceCreate(nil, domain, kind, name, 0)", "URL"],
  ["let fd = socket(AF_INET, SOCK_STREAM, 0)", "URL"],
  ["_ = connect(fd, address, size)", "URL"],
  ["_ = bind(fd, address, size)", "URL"],
  ["_ = sendto(fd, bytes, count, 0, address, size)", "URL"],
  ["self.performSelector(inBackground: #selector(work), with: nil)", "concurrency"],
  ["performSelector(onMainThread: #selector(work), with: nil, waitUntilDone: false)", "concurrency"],
  ["perform(#selector(work), with: nil, afterDelay: 1)", "concurrency"],
  ["let reps = NSImageRep.imageReps(withContentsOf: noteURL)", "storage"],
  ["let reps = NSImageRep.imageReps(withContentsOfFile: path)", "storage"],
  ["let text = try NSAttributedString(url: noteURL, options: [:], documentAttributes: nil)", "storage"],
  ["let text = NSAttributedString(path: path, documentAttributes: nil)", "storage"],
  ["let data = CGDataProvider(url: url as CFURL)", "storage"],
  ["let data = CGDataProvider(filename: path)", "storage"],
  ["let pdf = CGPDFDocument(url as CFURL)", "storage"],
  ["let image = CGImageSourceCreateWithURL(url as CFURL, nil)", "storage"],
  ["let folder = URL.applicationSupportDirectory", "storage"],
  ["let folder = URL.documentsDirectory", "storage"],
  ["let url = URL(fileURLWithFileSystemRepresentation: path, isDirectory: false, relativeTo: nil)", "storage"],
  ['Text(.init("[Open](https://example.com/?q=\\(row.title))"))', "URL"],
  ['Text(try! AttributedString(markdown: text))', "URL"],
  ['Text("[Mail](mailto:someone)")', "URL"],
  ["s.link = URL(string: address)", "URL"],
  ["s.link=url", "URL"],
]) {
  test(`a risky token added in P-AM is risky: ${line}`, () => {
    risky({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` }, kind);
    risky({}, { "Apps/Mac/Tests/ProbeTests.swift": `${line}\n` }, kind);
  });
}

for (const line of [
  "NavigationLink(value: item) { }",
  "let unlinked = rows.unlink",
  "items.link(to: other)",
  "let lockedOut = false",
  "let dirName = folder.name",
  "Text(isolatedCount.formatted())",
  "items.connect(to: other)",
  "let socketCount = rows.count",
  "let contents = item.contents",
  "let row = rows[index](value)",
  'Text("[draft]")',
  "let linked = row.isLinked",
]) {
  test(`a harmless line next to a P-AM token passes: ${line}`, () => {
    plain({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` });
  });
}

test("a markdown link in a String Catalog's value is risky", () => {
  const catalog = "Apps/Mac/Resources/Localizable.xcstrings";
  const value = (text) => `{\n  "strings" : {\n    "Open" : {\n      "localizations" : { "en" : { "stringUnit" : { "value" : "${text}" } } }\n    }\n  }\n}\n`;
  risky({}, { [catalog]: value("[Open](https://example.com)") }, "URL");
  plain({}, { [catalog]: value("Open [this] one") });
});

// The screen slices S4-2 and S5 (owner, 2026-11-11): on the repository's own files, a new screen,
// its sidebar case and its shortcut compute plain; the held line removal stays risky.
const repoRoot = join(dirname(fileURLToPath(import.meta.url)), "..");
const own = (path) => readFileSync(join(repoRoot, path), "utf8");
const screenFiles = ["Apps/Mac/Sources/RootView.swift", "Apps/Mac/Sources/ViewCommands.swift", "Apps/Mac/Sources/LineRemoval.swift", today];

// Each edit must find its text, so a test cannot pass on an edit that did nothing.
function edited(path, ...edits) {
  let text = own(path);
  for (const [old, replacement] of edits) {
    assert.ok(text.includes(old), `${path} no longer holds: ${old}`);
    text = text.replace(old, replacement);
  }
  return text;
}

// The edits are anchored on the lines a screen slice adds to, not on lines it rewrites: the
// sidebar enum's header, the sidebar list, the detail's switch on the selection and the View
// menu's group (S4-2a rewrote the old anchor, `TodayDetail(…)`, into that switch; PR #58 round 1).
test("a screen slice computes plain: a new view, a sidebar case and its shortcut", () => {
  const base = Object.fromEntries(screenFiles.map((path) => [path, own(path)]));
  plain(base, {
    "Apps/Mac/Sources/Week/WeekView.swift": "import SwiftUI\n\nstruct WeekView: View {\n  var body: some View { Text(\"Week\") }\n}\n",
    "Apps/Mac/Sources/RootView.swift": edited(
      "Apps/Mac/Sources/RootView.swift",
      ["enum SidebarItem: Hashable {\n", "enum SidebarItem: Hashable {\n  case week\n"],
      [
        "      List(selection: $model.selection) {\n",
        '      List(selection: $model.selection) {\n        Label("Week", systemImage: "calendar").tag(SidebarItem.week)\n',
      ],
      ["        switch model.selection {\n", "        switch model.selection {\n        case .week: WeekView()\n"],
    ),
    "Apps/Mac/Sources/ViewCommands.swift": edited(
      "Apps/Mac/Sources/ViewCommands.swift",
      [
        "    CommandGroup(before: .sidebar) {\n",
        '    CommandGroup(before: .sidebar) {\n      Button("Week") { model.selection = .week }\n        .keyboardShortcut("2", modifiers: .command)\n',
      ],
    ),
  });
});

test("a slice that touches the held line removal computes risky", () => {
  const base = Object.fromEntries(screenFiles.map((path) => [path, own(path)]));
  risky(
    base,
    { "Apps/Mac/Sources/LineRemoval.swift": edited("Apps/Mac/Sources/LineRemoval.swift", ["        Divider()\n", "        Divider().padding(.top, 2)\n"]) },
    "a path outside the plain list",
  );
});

test("changedLines counts added and removed lines, and null for a binary change", () => {
  const text = twoCommits({}, { "fixtures/a.md": "1\n2\n3\n" });
  assert.equal(changedLines(text.git, text.from, text.to), 3);
  const binary = twoCommits({}, { "fixtures/data.bin": Buffer.from([0, 1, 2]) });
  assert.equal(changedLines(binary.git, binary.from, binary.to), null);
});

// S4-2a as merged (PR #58), read from the repository's history: its Core and test files compute
// plain under P-AM's rules, except the test of the held line removal; the rest stays risky for its
// own reasons. CI's docs job checks out full history (fetch-depth: 0).
const s42a = { base: "5728d4f8c0aa5f8097f971f0a240c581f27b0b89", head: "3d398b86d3562164bc9b17f53540a68c63456fc9" };
const repoGit = (args, options = {}) => {
  const result = spawnSync("git", args, { cwd: repoRoot, encoding: "utf8", maxBuffer: 1 << 30, ...options });
  assert.equal(result.status, 0, `git ${args.join(" ")}\n${result.stderr}`);
  return result.stdout;
};

test("S4-2a: its Core and test files compute plain; the rest stays risky for its own reasons", () => {
  for (const commit of [s42a.base, s42a.head]) {
    const found = spawnSync("git", ["cat-file", "-e", `${commit}^{commit}`], { cwd: repoRoot });
    assert.equal(found.status, 0, `the S4-2a commit ${commit} is missing: this test needs the full history (git fetch --unshallow)`);
  }
  const changes = readChanges(repoGit, s42a.base, s42a.head);
  const judged = Object.fromEntries(changes.map((change) => [change.path, classify([change], []).reasons]));
  for (const path of [
    "MoonShineCore/Tests/MoonShineCoreTests/LinesTests.swift",
    "MoonShineCore/Tests/MoonShineCoreTests/TestWorld.swift",
    "Apps/Mac/Tests/TodayScreenTests.swift",
    "Apps/Mac/Sources/Lines/LinesFormat.swift",
    "Apps/Mac/Sources/Lines/LinesScreen.swift",
    "Apps/Mac/Sources/Lines/LinesView.swift",
    "Apps/Mac/Sources/Lines/Sparkline.swift",
    "Apps/Mac/Sources/RootView.swift",
    "Apps/Mac/Sources/ViewCommands.swift",
    "Apps/Mac/Resources/Localizable.xcstrings",
    "docs/method/forecast.md",
    "docs/method/log/2026-11.md",
    // P-HR: specs and design notes are plain.
    spec,
    "design/README.md",
    "design/components.md",
    "design/copy.md",
    "design/demo-data.md",
    "design/principles.md",
    "design/screens/line-detail.md",
    "design/screens/lines.md",
    "design/screens/week.md",
  ]) {
    assert.deepEqual(judged[path], [], `${path}: ${judged[path]?.join("; ")}`);
  }
  assert.deepEqual(judged["Apps/Mac/Tests/LinesScreenTests.swift"], ["a risky token (line removal) in or next to a change: \"Apps/Mac/Tests/LinesScreenTests.swift\""]);
  const byPath = Object.entries(judged).filter(([, reasons]) => reasons.some((reason) => reason.startsWith("a path outside the plain list")));
  assert.deepEqual(
    byPath.map(([path]) => path).sort(),
    [
      "Adapters/Tests/OmniFocusAdapterTests/DemoDataGoldenTests.swift",
      "Adapters/Tests/OmniFocusAdapterTests/OverviewSmokeTests.swift",
      "Apps/Mac/Sources/LineRemoval.swift",
      // P-GQ: the old path of Overview, which moved to Derived/.
      "MoonShineCore/Sources/MoonShineCore/Services/Overview.swift",
      "scripts/plain-rules.test.mjs",
    ],
  );
  assert.equal(Object.keys(judged).length, 27);
  assert.equal(classify(changes, []).plain, false);
});

// P-GX round 1 (owner, 2026-11-28): the adapter tests stay risky by path, as before P-GX. A line
// scan cannot close what a test reaches through them: a path literal to the data folder, a walk up
// from an unchanged global such as `fixtureURL`, or a bridge built with its default runner name no
// token. Their scan moves to the usage period.
for (const [name, text] of [
  ["a changed number in an #expect", "#expect(Fields.count == 4)"],
  ["the store at a literal path", 'let store = try SQLiteStore(path: "/Users/someone/Library/Application Support/MoonShine/MoonShine.sqlite")'],
  ["a walk up from an unchanged global", 'let store = try SQLiteStore(path: fixtureURL.deletingLastPathComponent().appending(path: "../../../Library").path)'],
  ["the bridge's default runner", "let bridge: OmniFocusBridge = .init(script: bridgeScript)"],
  ["a wrapped bridge", "Wrapper(bridge: .init(script: bridgeScript, timeout: .seconds(5)))"],
  ["the bridge from an extension", "Self(script: script)"],
  ["the CLI's store removal", "try MoonShineImport.removeStore(at: MoonShineImport.storePath(base: base))"],
]) {
  test(`P-GX round 1: an adapter test stays risky by path: ${name}`, () => {
    risky({}, { "Adapters/Tests/OmniFocusAdapterTests/ProbeTests.swift": `${text}\n` }, "a path outside the plain list");
  });
}

test("P-GX round 1: the adapter modules stay risky imports outside the package", () => {
  risky({}, { "Apps/Mac/Tests/ProbeTests.swift": "@testable import CalendarAdapter\n" }, "an import");
  risky({}, { "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift": "import SQLiteStore\n" }, "an import");
  risky({}, { "Apps/Mac/Sources/Today/Probe.swift": "import OmniFocusAdapter\n" }, "an import");
});

// P-GX: the URL openers that check-vault-writes.mjs fails in Apps/, as AM's second layer (S4-5).
for (const line of [
  ".environment(\\.openURL, OpenURLAction { _ in .discarded })",
  "Link<Text>(destination: url) { Text(\"a\") }",
  "Link.init(destination: url) { }",
  "LSOpenCFURLRef(url as CFURL, nil)",
  "LSOpenURLsWithRole(urls, .all, nil, nil, nil, 0)",
  "AESendMessage(&event, nil, 0, 0)",
  "let view = WKWebView()",
  "let view = WebView()",
  "let page = WebPage()",
  "let text = NSTextView()",
  "let safari = SFSafariViewController(url: url)",
  "UIApplication.shared.open(url)",
  "let text = try AttributedString.init(markdown: source)",
  "let key = NSAttributedString.Key.link",
  "text[range][.link] = url",
  "let attributes: [NSAttributedString.Key: Any] = [.link: url]",
  "  .link: url,",
  "storage.addAttribute(.link, value: url, range: range)",
  'Text("Read [the guide](<https://example.com>)")',
  'Text("See <https://example.com>")',
]) {
  test(`P-GX: a URL opener is risky: ${line}`, () => {
    risky({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` }, "URL");
    risky({}, { "Apps/Mac/Tests/ProbeTests.swift": `${line}\n` }, "URL");
  });
}

for (const line of [
  "NavigationLink<Text, Text>(destination: Text(\"a\")) { }",
  "SettingsLink { Text(\"Settings\") }",
  ".buttonStyle(.link)",
  "let link = row.link",
  // P-PNG: a comparison opens nothing (R1-Yd's false positive, YearReviewScreenTests.swift:375).
  // `==` and `===` test the `(?!=)`; `!=` never matched `\.link\s*=` and guards against a regression.
  '#expect(left.allSatisfy { $0.link == "Open Artifacts 2026" })',
  "if row.link != title { }",
  "let same = row.link===other",
]) {
  test(`P-GX: a harmless line next to a URL opener passes: ${line}`, () => {
    plain({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` });
  });
}

// P-GX item 5 (owner, 2026-11-28): `.task(` as an implicit member in an argument or a value, or on
// `OpenTarget`, is the app's enum case, never SwiftUI's modifier, which needs a view before it.
for (const line of [
  ".task { await x() }",
  ".task(id: day) {",
  ".task(priority: .low) {",
  "content.task(",
  ".task(card.id)",
  ".task(reload)",
  "openTarget(content.task(reload))",
]) {
  test(`P-GX: a .task modifier stays risky: ${line}`, () => {
    risky({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` }, "concurrency");
    risky({}, { "Apps/Mac/Tests/ProbeTests.swift": `${line}\n` }, "concurrency");
  });
}

for (const line of [
  "openTarget(.task(item.id))",
  ".opensOnDoubleClick(.task(id))",
  "model.open( .task(id))",
  "let targets = [.task(a), .task(b)]",
  "let target: OpenTarget = .task(id)",
  "let target = OpenTarget.task(id)",
  "case .task(let id):",
]) {
  test(`P-GX: the app's .task case passes: ${line}`, () => {
    plain({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` });
    plain({}, { "Apps/Mac/Tests/ProbeTests.swift": `${line}\n` });
  });
}

test("P-GX: a link target in angle brackets, or an autolink, in a String Catalog's value is risky", () => {
  const catalog = "Apps/Mac/Resources/Localizable.xcstrings";
  const value = (text) => `{\n  "strings" : {\n    "Open" : {\n      "localizations" : { "en" : { "stringUnit" : { "value" : "${text}" } } }\n    }\n  }\n}\n`;
  risky({}, { [catalog]: value("Read [the guide](<https://example.com>)") }, "URL");
  risky({}, { [catalog]: value("See <https://example.com>") }, "URL");
  plain({}, { [catalog]: value("Open <this> one") });
});

// P-GX round 1: an autolink of any scheme CommonMark allows, and a generic clause that is none.
test("P-GX round 1: an autolink of another scheme is risky; a generic clause passes", () => {
  risky({}, { "Apps/Mac/Sources/Today/Probe.swift": 'Text("Mail <mailto:someone@example.com>")\n' }, "URL");
  plain({}, { "Apps/Mac/Sources/Today/Probe.swift": "func first<T: Equatable>(_ items: [T]) -> T? { items.first }\n" });
  plain({}, { "Apps/Mac/Sources/Today/Probe.swift": "let pairs: Dictionary<String, Int> = [:]\n" });
});

// Lines with a long run of spaces where a pattern could match them more than one way: the link
// target (round 1: 750 ms on 40,000 spaces) and the `.task` shapes, whose lookbehinds rescanned the
// run at every position (minutes on 200,000). classify runs in a child bounded far above a linear
// run, so a quadratic one fails here instead of holding CI. The lines go through stdin: Linux caps
// one argument at 128 KiB.
test("P-GX round 1: the link and .task patterns stay linear on a long run of spaces", () => {
  const spaces = " ".repeat(200_000);
  const lines = [`Text("](${spaces}x")`, `let a = (${spaces}x)`, `let b = OpenTarget${spaces}x`, `case ${spaces}x`];
  const script = [
    `import { readFileSync } from "node:fs";`,
    `import { classify } from ${JSON.stringify(pathToFileURL(join(repoRoot, "scripts/guard/plain-rules.mjs")).href)};`,
    `const lines = JSON.parse(readFileSync(0, "utf8"));`,
    `const hunk = lines.map((text) => ({ kind: "+", text }));`,
    `const change = { path: "Apps/Mac/Sources/Today/Probe.swift", oldMode: "100644", newMode: "100644", status: "M", binary: false, hunks: [hunk] };`,
    `console.log(JSON.stringify(classify([change], [])));`,
  ].join("\n");
  const start = Date.now();
  const result = spawnSync(process.execPath, ["--input-type=module", "-e", script], {
    input: JSON.stringify(lines),
    encoding: "utf8",
    timeout: 30_000,
    maxBuffer: 1 << 24,
  });
  console.log(`four lines of 200,000 spaces: ${Date.now() - start} ms`);
  assert.equal(result.error?.code, undefined, "classify did not end within 30 s");
  assert.deepEqual(JSON.parse(result.stdout), { plain: true, reasons: [] }, result.stderr);
});

// P-GQ item 4 (owner, 2026-11-30): Core is plain by placement. Derived/ holds the pure derivations
// the owner placed there (PR #83 round 1: Horizon and DayLoad went back); a new file in it changes
// this list, a risky path, so the owner merges that PR and sees why. U-3 (owner, 2026-12-07) adds
// LoggedTime.swift, the latest logged day per line read through the hours ledger. X5 (owner,
// 2026-12-12) adds TimeWeek.swift, the Time view's week over the same ledger. R1a (owner,
// 2026-12-13, the plan's approval) adds PeriodReview.swift, the quarterly review over the store.
// LT2b (owner, 2026-12-21, the plan's approval) adds DayBoundaries.swift, a day's wake and bed over
// the stored rows; only the app and tests may call it. L-1 (owner, 2026-12-26) adds WeekAccount.swift,
// the week's account of hours above Lines over the same ledger. HZ-1 (owner, 2026-12-29, the plan's
// approval) adds Horizons.swift, the Horizons page over the stored notes, lines and artifacts. TD-1
// (owner, 2027-01-01, the plan's approval) adds TimeDay.swift, Time's Day over the stored rows, and
// CoreLayout.swift, the places of its rows beside the core column.
const derivedFolder = "MoonShineCore/Sources/MoonShineCore/Derived/";
const derivedFiles = () => repoGit(["ls-files", "-z", "--", derivedFolder]).split("\0").filter(Boolean);
test("P-GQ: Derived/ holds only the files the owner placed there", () => {
  assert.deepEqual(
    derivedFiles().map((path) => path.slice(derivedFolder.length)).sort(),
    [
      "CoreLayout.swift",
      "DayBoundaries.swift",
      "Horizons.swift",
      "HoursLedger.swift",
      "LoggedTime.swift",
      "Overview.swift",
      "PeriodReview.swift",
      "Stats.swift",
      "TimeDay.swift",
      "TimeWeek.swift",
      "Trace.swift",
      "WeekAccount.swift",
    ],
  );
});

// PR #83 round 1 (owner): only the app and tests use what Derived/ declares. A risky Core file or an
// adapter that calls into it would make a plain edit there change what is parsed or stored.
test("P-GQ: no Core file outside Derived/ and no adapter source names a type Derived/ declares", () => {
  const declared = /^(?:(?:public|package|internal)\s+)*(?:struct|enum|class|actor|protocol|extension|func|typealias|let|var)\s+(\w+)/gm;
  const names = derivedFiles().flatMap((path) => [...readFileSync(join(repoRoot, path), "utf8").matchAll(declared)].map((match) => match[1]));
  assert.ok(names.length > 30, `only ${names.length} names read`);
  const uses = new RegExp(`(?<![A-Za-z0-9_])(?:${names.join("|")})(?![A-Za-z0-9_])`);
  const sources = repoGit(["ls-files", "-z", "--", "MoonShineCore/Sources/*.swift", "Adapters/Sources/*.swift"]).split("\0").filter(Boolean);
  const found = sources.filter((path) => !path.startsWith(derivedFolder) && uses.test(readFileSync(join(repoRoot, path), "utf8")));
  assert.ok(sources.length > 50, `only ${sources.length} sources read`);
  assert.deepEqual(found, []);
});

const derived = "MoonShineCore/Sources/MoonShineCore/Derived/Probe.swift";
const view = "Apps/Mac/Sources/Today/Probe.swift";
const coreTests = "MoonShineCore/Tests/MoonShineCoreTests/ProbeTests.swift";

// The token additions: file metadata and bundle reads, logs (rule 5), and in Core sources a stored
// or decoded shape, a retention field or a description, which a risky file's interpolation prints.
for (const [line, kind, paths] of [
  ["let values = try url.resourceValues(forKeys: [.nameKey])", "storage", [today, derived, coreTests]],
  ["try url.setResourceValues(values)", "storage", [today, derived, coreTests]],
  ["let coordinator = NSFileCoordinator()", "storage", [today, derived, coreTests]],
  ["final class Watch: NSObject, NSFilePresenter {", "storage", [today, derived]],
  ["let versions = NSFileVersion.otherVersionsOfItem(at: url)", "storage", [today, derived]],
  ["let url = Bundle.main.url(forResource: name, withExtension: \"json\")", "storage", [today, derived]],
  ["_ = stat(path, &info)", "storage", [today, derived, coreTests]],
  ["_ = lstat(path, &info)", "storage", [today, derived]],
  ["_ = fstatat(fd, path, &info, 0)", "storage", [today, derived]],
  ["_ = statfs(path, &info)", "storage", [today, derived]],
  ["_ = readlink(path, &buffer, size)", "storage", [today, derived]],
  ["_ = getattrlist(path, &list, &buffer, size, 0)", "storage", [today, derived]],
  ["_ = setattrlist(path, &list, &buffer, size, 0)", "storage", [today, derived]],
  [".fileMover(isPresented: $moving, file: url) { _ in }", "storage", [today]],
  ["Text(title).exportsItemProviders([.plainText]) { [] }", "drag, pasteboard or sharing", [today]],
  ["print(row.title)", "log", [today, derived]],
  ["Swift.print(row.title)", "log", [today, derived]],
  ["debugPrint(row)", "log", [today, derived]],
  ["dump(row)", "log", [today, derived]],
  ["NSLog(\"%@\", title)", "log", [today, derived]],
  ["Foundation.NSLog(\"%@\", title)", "log", [today, derived]],
  ["fputs(title, stderr)", "log", [today, derived]],
  ["puts(title)", "log", [today, derived]],
  ["let out = stdout", "log", [today, derived]],
  ["struct Row: Codable {", "stored shape or description", [derived]],
  ["extension Row: Decodable {", "stored shape or description", [derived]],
  ["extension Row: Encodable {", "stored shape or description", [derived]],
  ["enum Keys: String, CodingKey {", "stored shape or description", [derived]],
  ["init(from decoder: Decoder) throws {", "stored shape or description", [derived]],
  ["func encode(to encoder: Encoder) throws {", "stored shape or description", [derived]],
  ["let decoded = try JSONDecoder().decode(Row.self, from: data)", "stored shape or description", [derived]],
  ["let gone = row.removedAt != nil", "stored shape or description", [derived]],
  ["extension Row: CustomStringConvertible {", "stored shape or description", [derived]],
  ["extension Row: CustomDebugStringConvertible {", "stored shape or description", [derived]],
  ["extension Failure: LocalizedError {", "stored shape or description", [derived]],
  ["extension Failure: CustomNSError {", "stored shape or description", [derived]],
  ["struct Row: Codable {", "stored shape or description", ["MoonShineCore/Sources/MoonShineFixtures/Probe.swift"]],
  // PR #83 round 1: the rest of the metadata calls, the singular resource value, other writes to
  // stderr and stdout, the trap functions, whose message goes to stderr and the crash report, and
  // more descriptions and decoders.
  ...[
    "getattrlistat", "setattrlistat", "fgetattrlist", "fsetattrlist", "getattrlistbulk", "chflags", "lchflags", "fchflags",
    "utime", "access", "faccessat", "getxattr", "fgetxattr", "listxattr", "flistxattr", "glob", "fstat", "pathconf", "fpathconf",
  ].map((name) => [`_ = ${name}(path, &info, 0)`, "storage", [today, derived, coreTests]]),
  ["let hidden = try (url as NSURL).getResourceValue(&value, forKey: .isHiddenKey)", "storage", [today, derived, coreTests]],
  ["try (url as NSURL).setResourceValue(true, forKey: .isHiddenKey)", "storage", [today, derived, coreTests]],
  ...["perror", "CFShow", "vdprintf", "dprintf", "vprintf", "vfprintf", "putchar"].map((name) => [`${name}(title)`, "log", [today, derived]]),
  ...["fatalError", "precondition", "preconditionFailure", "assert", "assertionFailure"].map((name) => [
    `${name}("no slot for \\(event.title)")`,
    "log",
    [today, derived],
  ]),
  ["precondition(rows.isEmpty, \"rows: \\(rows)\")", "log", [today, derived]],
  ["Swift.fatalError(\"\\(title)\")", "log", [today, derived]],
  ["extension Row: LosslessStringConvertible {", "stored shape or description", [derived]],
  ["extension Row: CustomReflectable {", "stored shape or description", [derived]],
  ["let object = try JSONSerialization.jsonObject(with: data)", "stored shape or description", [derived]],
  ["let list = try PropertyListSerialization.propertyList(from: data, format: nil)", "stored shape or description", [derived]],
  ["let row = try NSKeyedUnarchiver.unarchivedObject(ofClass: Row.self, from: data)", "stored shape or description", [derived]],
  ["  public var description: String { title }", "stored shape or description", [derived]],
  ["  var debugDescription: String {", "stored shape or description", [derived]],
  ["  public var errorDescription: String? {", "stored shape or description", [derived]],
  ["  var failureReason: String? { nil }", "stored shape or description", [derived]],
]) {
  for (const path of paths) {
    test(`P-GQ: a new token is risky: ${line} in ${path}`, () => risky({}, { [path]: `${line}\n` }, kind));
  }
}

// Logs and bundle reads pass in test files, which print their timings by rule and read fixtures;
// the Core-only kind passes in the app, whose views store nothing through it.
for (const [line, paths] of [
  ["print(\"took \\(took) ms\")", [coreTests, "Apps/Mac/Tests/ProbeTests.swift"]],
  ["dump(rows)", [coreTests]],
  ["let url = try #require(Bundle.module.url(forResource: \"a\", withExtension: \"json\"))", ["Apps/Mac/Tests/ProbeTests.swift"]],
  ["extension Row: CustomStringConvertible {", [view]],
  // PR #83 round 1: the boundaries, each pinned by a line a mutation would turn risky.
  ...[
    "struct Row: Codable {",
    "let decoded = try JSONDecoder().decode(Row.self, from: data)",
    "let gone = row.removedAt != nil",
    "  var description: String { title }",
  ].map((line) => [line, [view, coreTests, "Apps/Mac/Tests/ProbeTests.swift"]]),
  ...[
    "debugPrint(row)",
    "NSLog(\"%@\", title)",
    "fputs(\"took \\(took) ms\\n\", stderr)",
    "puts(title)",
    "let out = stdout",
    "perror(title)",
    "fatalError(\"unreachable\")",
    "precondition(rows.isEmpty)",
    "preconditionFailure(\"no rows\")",
    "assert(rows.isEmpty)",
    "assertionFailure(\"no rows\")",
  ].map((line) => [line, [coreTests, "Apps/Mac/Tests/ProbeTests.swift"]]),
  ["let item = items.first(where: { $0.isPrinted })", [view, derived]],
  ["let rows = items.filter(\\.isAccessible).map(\\.globalID)", [view, derived]],
  ["Text(title).accessibilityLabel(label)", [view, derived]],
  ["let stats = Stats(lines: lines)", [view, derived]],
  ["let footprint = rows.count", [view, derived]],
  ["let status = row.status", [view, derived]],
]) {
  for (const path of paths) {
    test(`P-GQ: a line the new tokens do not name passes: ${line} in ${path}`, () => plain({}, { [path]: `${line}\n` }));
  }
}

// P-GQ item 5 (owner, 2026-11-30): `.task` where it is read as a property passes: before `,`, before
// `)` unless a call follows it, before `=` (not `==`), `==`, `!=` or `??`, and at a line's end. That
// makes an unapplied reference to the modifier plain too (`let run = view.task`, which compiles), and
// a call through a cast, which is the same reference class; a direct call, `(view.task)(.low) { }`,
// stays risky. Before a comment it stays risky too (PR #83 round 1, owner): the modifier's closure can
// follow on the next line, and lint passes that form.
for (const line of [
  "foo(entry.task)",
  "let keys = rows.map(\\.task)",
  "let pair = (entry.task, b)",
  "let t = entry.task",
  "let title = entry.task.title",
  "self.task = task",
  "#expect(entry.task == id)",
  "if entry.task != nil { }",
  "let t = entry.task ?? fallback",
  "let run = view.task",
  "apply(view.task)",
]) {
  for (const path of plainSwiftPaths) {
    test(`P-GQ: a .task read passes: ${line} in ${path}`, () => plain({}, { [path]: `${line}\n` }));
  }
}

for (const line of [
  "(view.task)(.low) { reload() }",
  "(view.task) (.low) { reload() }",
  "let t = entry.task?.title",
  "let t = entry.task!",
  "let titles = rows.map { $0.task }",
  "let t = rows[keyPath: \\.task]",
  "let pairs = [entry.task: 1]",
  "guard let t = entry.task else { return }",
  "if let t = entry.task {",
  "switch entry.task {",
  "let t = entry.task;",
  "let t = entry.task // the row's task",
  "Text(title).task  // reload on appear",
]) {
  test(`P-GQ: a .task in any other position stays risky: ${line}`, () => {
    risky({}, { "Apps/Mac/Sources/Today/Probe.swift": `${line}\n` }, "concurrency");
    risky({}, { "Apps/Mac/Tests/ProbeTests.swift": `${line}\n` }, "concurrency");
  });
}

// A known gap (owner, 2026-11-30): a trailing closure on the next line is the modifier, and neither
// line names a token. Only the review covers it: lint fails the bare form, but not every form (a
// `// swift-format-ignore` line above it skips that lint). With a comment after `.task` it stays risky.
test("P-GQ: the modifier with its closure on the next line passes, a known gap", () => {
  plain({}, { "Apps/Mac/Sources/Today/Probe.swift": "    Text(title).task\n    { reload() }\n" });
  plain({}, { "Apps/Mac/Sources/Today/Probe.swift": "    // swift-format-ignore\n    Text(title).task\n    { reload() }\n" });
  risky({}, { "Apps/Mac/Sources/Today/Probe.swift": "    Text(title).task // x\n    { reload() }\n" }, "concurrency");
});

// The new shape on long runs of spaces, each line judged on its own in a child bounded far above a
// linear run (as above).
test("P-GQ: the .task read shape stays linear on a long run of spaces", () => {
  const spaces = " ".repeat(200_000);
  const lines = [
    [`let t = entry.task${spaces}`, true],
    [`let t = entry.task${spaces}x`, false],
    [`foo(entry.task)${spaces}x`, true],
    [`(view.task)${spaces}(x)`, false],
    [`let t = entry.task${spaces}== id`, true],
    [`${"entry.task ".repeat(20_000)}x`, false],
  ];
  const script = [
    `import { readFileSync } from "node:fs";`,
    `import { classify } from ${JSON.stringify(pathToFileURL(join(repoRoot, "scripts/guard/plain-rules.mjs")).href)};`,
    `const lines = JSON.parse(readFileSync(0, "utf8"));`,
    `const change = (text) => ({ path: "Apps/Mac/Sources/Today/Probe.swift", oldMode: "100644", newMode: "100644", status: "M", binary: false, hunks: [[{ kind: "+", text }]] });`,
    `console.log(JSON.stringify(lines.map((text) => classify([change(text)], []).plain)));`,
  ].join("\n");
  const start = Date.now();
  const result = spawnSync(process.execPath, ["--input-type=module", "-e", script], {
    input: JSON.stringify(lines.map(([text]) => text)),
    encoding: "utf8",
    timeout: 30_000,
    maxBuffer: 1 << 24,
  });
  console.log(`six long .task lines: ${Date.now() - start} ms`);
  assert.equal(result.error?.code, undefined, "classify did not end within 30 s");
  assert.deepEqual(JSON.parse(result.stdout), lines.map(([, plainLine]) => plainLine), result.stderr);
});
