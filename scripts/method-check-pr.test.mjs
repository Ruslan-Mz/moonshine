// Tests for the pull request's slice-file check (scripts/method/check-pr.mjs; P-ML, job `method`):
// node --test scripts/method-check-pr.test.mjs
// Each test builds a throwaway repository: `main` with one merged slice file, a PR branch from it,
// and `main` moved on after the branch point, as it is for every PR behind main. The event file
// has GitHub's shape. git reads no global or system config, in the tests' own calls and in the
// script's (the environment below is inherited by both). Every value is invented.
process.env.GIT_CONFIG_GLOBAL = "/dev/null";
process.env.GIT_CONFIG_NOSYSTEM = "1";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { checkPullRequest } from "./method/check-pr.mjs";
import { makeGit, sliceFolder } from "./method/slices.mjs";

const script = join(dirname(fileURLToPath(import.meta.url)), "method", "check-pr.mjs");
const marker = "Zephyrine Quolltail";
// Fixed dates, so every test repository's first commit has the same hash: the branch point the
// slice files name, which the check requires on the PR's history (PR #86 round 1).
const env = { ...process.env, GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1", GIT_AUTHOR_DATE: "1800000000 +0000", GIT_COMMITTER_DATE: "1800000000 +0000" };

/// A repository in a new temporary folder with the first commit every test starts from.
function firstCommit() {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "method-pr-")));
  const cwd = join(root, "work");
  mkdirSync(cwd);
  const git = (...args) => {
    const result = spawnSync("git", ["-c", "user.name=T", "-c", "user.email=t@example.invalid", "-c", "init.defaultBranch=main", ...args], { cwd, env, encoding: "utf8" });
    assert.equal(result.status, 0, `git ${args.join(" ")}\n${result.stderr}`);
    return result.stdout.trim();
  };
  git("init", "-q", ".");
  writeFileSync(join(cwd, "README.md"), "hello\n");
  git("add", "--", "README.md");
  git("commit", "-q", "-m", "first");
  return { root, cwd, git };
}
const at = firstCommit().git("rev-parse", "HEAD");

const logColumns = ["Date", "Agent", "Prompts", "Δ lines", "Accepted as-is", "Review findings", "Owner time", "Wall time", "Tokens / cost", "Notes"];

function sliceText(id, { estimate = "100", branchPoint = at } = {}) {
  const log = logColumns.map((column) => `| ${column} | ${column === "Date" ? "2026-12-01" : "n/a"} |`).join("\n");
  return [
    "---",
    `slice: ${id}`,
    "kind: product",
    "class: plain",
    `estimate: ${estimate}`,
    "factor: 1.45",
    `at: ${branchPoint}`,
    "---",
    "",
    "## Heads",
    "",
    "| Head | Net | Added | Removed |",
    "| --- | --- | --- | --- |",
    "| first | 120 | 130 | 10 |",
    "",
    "## Method log",
    "",
    "| Column | Value |",
    "| --- | --- |",
    log,
    "",
  ].join("\n");
}

const file = (id) => `${sliceFolder}/${id}.md`;

/// main has U-9.md merged; branch `pr` from it adds P2-X9.md; then main merges Z-1.md.
function setUp({ own = { [file("P2-X9")]: sliceText("P2-X9") }, remove = [], body = "Class: plain\n\nSlice: P2-X9\n\nWhat it does.\n" } = {}) {
  const { root, cwd, git } = firstCommit();
  const write = (path, text) => {
    mkdirSync(dirname(join(cwd, path)), { recursive: true });
    writeFileSync(join(cwd, path), text);
    git("add", "--", path);
  };
  const merge = (branch, files) => {
    git("switch", "-q", "-c", branch, "main");
    for (const [path, text] of Object.entries(files)) write(path, text);
    git("commit", "-q", "-m", `add ${branch}`);
    git("switch", "-q", "main");
    git("merge", "-q", "--no-ff", "-m", `merge ${branch}`, branch);
  };
  merge("u", { [file("U-9")]: sliceText("U-9") });
  git("switch", "-q", "-c", "pr", "main");
  write("docs/specs/x.md", "a change\n");
  for (const [path, text] of Object.entries(own)) write(path, text);
  for (const path of remove) git("rm", "-q", "--", path);
  git("commit", "-q", "-m", "the PR");
  const head = git("rev-parse", "HEAD");
  git("switch", "-q", "main");
  merge("z", { [file("Z-1")]: sliceText("Z-1") });
  const base = git("rev-parse", "main");
  const event = { pull_request: { number: 7, body, base: { sha: base }, head: { sha: head } } };
  return { root, cwd, git, event, check: (changed = event) => checkPullRequest(makeGit(cwd), changed) };
}

function refused(problems, expected) {
  assert.ok(
    problems.some((problem) => problem.includes(expected)),
    `expected a problem with "${expected}", got ${JSON.stringify(problems)}`,
  );
  assert.ok(!problems.join("\n").includes("Zephyrine"), "a problem must not print the body or a file's text");
}

test("a PR that adds only its own slice file passes, though main moved on", () => {
  assert.deepEqual(setUp().check(), []);
});

test("a body with CRLF line ends still names its slice", () => {
  assert.deepEqual(setUp({ body: "Class: plain\r\n\r\nSlice: P2-X9\r\n" }).check(), []);
});

for (const [name, body, expected] of [
  ["no Slice line", "Class: plain\n", "the body has no line `Slice: <id>`"],
  ["a null body", null, "the body has no line `Slice: <id>`"],
  ["two Slice lines", "Slice: P2-X9\nslice: U-9\n", "more than one Slice line"],
  ["a Slice line in another case", "SLICE: P2-X9\n", "the Slice line is not `Slice: <id>`"],
  ["a Slice line with text after the id", `Slice: P2-X9 ${marker}\n`, "the Slice line is not `Slice: <id>`"],
  ["an invalid id", `Slice: ../${marker}\n`, "the Slice line is not `Slice: <id>`"],
]) {
  test(`the body is refused: ${name}`, () => {
    const context = setUp();
    refused(context.check({ ...context.event, pull_request: { ...context.event.pull_request, body } }), expected);
  });
}

test("the PR's own file missing is refused", () => {
  refused(setUp({ own: {} }).check(), "the PR adds no slice file named in its body");
});

test("a malformed own file is refused, by the problem's kind", () => {
  refused(setUp({ own: { [file("P2-X9")]: sliceText("P2-X9", { estimate: marker }) } }).check(), "the PR's slice file: estimate: not a whole number");
});

test("another slice file added is refused, counted, not named", () => {
  const problems = setUp({ own: { [file("P2-X9")]: sliceText("P2-X9"), [file("Q-1")]: sliceText("Q-1") } }).check();
  refused(problems, "1 other change under docs/method/slices/");
  assert.ok(!problems.join("\n").includes("Q-1"));
});

test("a merged slice file changed is refused", () => {
  refused(setUp({ own: { [file("P2-X9")]: sliceText("P2-X9"), [file("U-9")]: sliceText("U-9", { estimate: "999" }) } }).check(), "1 other change under docs/method/slices/");
});

test("a merged slice file deleted is refused", () => {
  refused(setUp({ remove: [file("U-9")] }).check(), "1 other change under docs/method/slices/");
});

test("a merged slice file renamed counts twice: its delete and its add", () => {
  refused(setUp({ remove: [file("U-9")], own: { [file("P2-X9")]: sliceText("P2-X9"), [file("U-8")]: sliceText("U-9") } }).check(), "2 other changes under docs/method/slices/");
});

test("a PR naming a slice whose file is already on main is refused: the file must be new", () => {
  const context = setUp({ own: { [file("U-9")]: sliceText("U-9", { estimate: "999" }) }, body: "Slice: U-9\n" });
  refused(context.check(), "the PR's slice file is not new");
});

test("a file in a subfolder of the slices folder counts as another change", () => {
  refused(setUp({ own: { [file("P2-X9")]: sliceText("P2-X9"), [`${sliceFolder}/x/P2-X9.md`]: sliceText("P2-X9") } }).check(), "1 other change");
});

// A correction (PR #86 round 1, owner): one line `Corrects: <id>[, <id>…]` lets the PR edit the named
// merged files, and them only; never delete or rename one.
const withCorrects = (line) => `Class: risky\n\nSlice: P2-X9\n${line}\n`;
const corrected = { [file("P2-X9")]: sliceText("P2-X9"), [file("U-9")]: sliceText("U-9", { estimate: "120" }) };

test("an edit of a merged slice file named on the Corrects line passes", () => {
  assert.deepEqual(setUp({ own: corrected, body: withCorrects("Corrects: U-9") }).check(), []);
});

test("the same edit without the Corrects line is refused", () => {
  refused(setUp({ own: corrected }).check(), "1 other change under docs/method/slices/");
});

test("a deletion is refused even when the Corrects line names it", () => {
  refused(setUp({ remove: [file("U-9")], body: withCorrects("Corrects: U-9") }).check(), "a corrected slice file is deleted or renamed");
});

test("a rename is refused even when the Corrects line names it", () => {
  const own = { [file("P2-X9")]: sliceText("P2-X9"), [file("U-8")]: sliceText("U-9") };
  const problems = setUp({ remove: [file("U-9")], own, body: withCorrects("Corrects: U-9") }).check();
  refused(problems, "a corrected slice file is deleted or renamed");
  refused(problems, "1 other change under docs/method/slices/");
});

test("a Corrects id that names no merged file is refused", () => {
  refused(setUp({ body: withCorrects("Corrects: U-7") }).check(), "a Corrects id names no merged slice file");
});

test("a corrected file that does not parse is refused, by the problem's kind", () => {
  const own = { [file("P2-X9")]: sliceText("P2-X9"), [file("U-9")]: sliceText("U-9", { estimate: marker }) };
  refused(setUp({ own, body: withCorrects("Corrects: U-9") }).check(), "a corrected slice file: estimate: not a whole number");
});

for (const [name, line, expected] of [
  ["two Corrects lines", "Corrects: U-9\ncorrects: Z-1", "more than one Corrects line"],
  ["a Corrects line with an invalid id", `Corrects: U-9, ${marker}`, "the Corrects line is not `Corrects: <id>[, <id>…]`"],
  ["a Corrects line naming an id twice", "Corrects: U-9, U-9", "the Corrects line is not `Corrects: <id>[, <id>…]`"],
  ["a Corrects line naming the PR's own slice", "Corrects: P2-X9", "the Corrects line names the PR's own slice"],
]) {
  test(`the Corrects line is refused: ${name}`, () => {
    refused(setUp({ body: withCorrects(line) }).check(), expected);
  });
}

test("the own file's branch point must be a commit on the PR's history", () => {
  const own = { [file("P2-X9")]: sliceText("P2-X9", { branchPoint: "0123456789abcdef0123456789abcdef01234567" }) };
  refused(setUp({ own }).check(), "the PR's slice file: at: not a commit on the PR's history");
});

// The workflow (PR #86 round 1): its trigger, its reads and its one command, pinned.
test("method.yml runs on pull_request with edited, reads the event file only, and runs the check", () => {
  const text = readFileSync(join(dirname(fileURLToPath(import.meta.url)), "..", ".github", "workflows", "method.yml"), "utf8");
  const lines = text.split("\n").filter((line) => line.trim() !== "" && !line.trim().startsWith("#"));
  assert.ok(lines.includes("  pull_request:"), "on pull_request");
  assert.ok(lines.includes("    types: [opened, synchronize, reopened, edited]"), "with edited");
  assert.ok(!/pull_request_target|workflow_dispatch|schedule|secrets\./.test(text), "no other event, no secret");
  assert.ok(lines.includes("  contents: read") && lines.includes("permissions:"), "read-only token");
  assert.ok(lines.includes("  method:"), "the job named method, which gh-post merge requires");
  assert.ok(lines.includes("          persist-credentials: false"), "no kept credentials");
  assert.ok(!lines.some((line) => /^\s*env:/.test(line)), "no env:, whose values the runner prints in the public log");
  assert.ok(!/\$\{\{/.test(text), "no event value in the workflow text");
  const runs = lines.filter((line) => /^\s*(?:-\s+)?run:/.test(line));
  assert.deepEqual(runs, ['        run: node scripts/method/check-pr.mjs "$GITHUB_EVENT_PATH"']);
});

test("an event without the two commits is refused", () => {
  const context = setUp();
  refused(context.check({ pull_request: { body: "Slice: P2-X9\n" } }), "the event names no base and head commit");
  refused(context.check({ pull_request: { body: "Slice: P2-X9\n", base: { sha: "x" }, head: { sha: "y" } } }), "the event names no base and head commit");
});

test("the command exits 0 on a clean PR and 1 on a refused one, never printing the body", () => {
  const context = setUp();
  const eventFile = join(context.root, "event.json");
  writeFileSync(eventFile, JSON.stringify(context.event));
  const clean = spawnSync(process.execPath, [script, eventFile], { cwd: context.cwd, env, encoding: "utf8" });
  assert.equal(clean.status, 0, clean.stderr);
  assert.match(clean.stdout, /the PR adds its own slice file and no other/);
  writeFileSync(eventFile, JSON.stringify({ ...context.event, pull_request: { ...context.event.pull_request, body: `Slice: ${marker}\n` } }));
  const broken = spawnSync(process.execPath, [script, eventFile], { cwd: context.cwd, env, encoding: "utf8" });
  assert.equal(broken.status, 1);
  assert.ok(!`${broken.stdout}${broken.stderr}`.includes("Zephyrine"));
});

test("the command refuses without an event file", () => {
  const context = setUp();
  const result = spawnSync(process.execPath, [script], { cwd: context.cwd, env, encoding: "utf8" });
  assert.equal(result.status, 2);
});
