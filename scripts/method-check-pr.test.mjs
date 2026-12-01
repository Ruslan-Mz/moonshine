// Tests for the pull request's slice-file check (scripts/method/check-pr.mjs; P-ML, job `method`):
// node --test scripts/method-check-pr.test.mjs
// Each test builds a throwaway repository: `main` with one merged slice file, a PR branch from it,
// and `main` moved on after the branch point, as it is for every PR behind main. The event file
// has GitHub's shape. git reads no global or system config. Every value is invented.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { checkPullRequest } from "./method/check-pr.mjs";
import { makeGit, sliceFolder } from "./method/slices.mjs";

const script = join(dirname(fileURLToPath(import.meta.url)), "method", "check-pr.mjs");
const marker = "Zephyrine Quolltail";
const at = "0123456789abcdef0123456789abcdef01234567";
const env = { ...process.env, GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1" };

const logColumns = ["Date", "Agent", "Prompts", "Δ lines", "Accepted as-is", "Review findings", "Owner time", "Wall time", "Tokens / cost", "Notes"];

function sliceText(id, { estimate = "100" } = {}) {
  const log = logColumns.map((column) => `| ${column} | ${column === "Date" ? "2026-12-01" : "n/a"} |`).join("\n");
  return [
    "---",
    `slice: ${id}`,
    "kind: product",
    "class: plain",
    `estimate: ${estimate}`,
    "factor: 1.45",
    `at: ${at}`,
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
  const root = realpathSync(mkdtempSync(join(tmpdir(), "method-pr-")));
  const cwd = join(root, "work");
  mkdirSync(cwd);
  const git = (...args) => {
    const result = spawnSync("git", ["-c", "user.name=T", "-c", "user.email=t@example.invalid", "-c", "init.defaultBranch=main", ...args], { cwd, env, encoding: "utf8" });
    assert.equal(result.status, 0, `git ${args.join(" ")}\n${result.stderr}`);
    return result.stdout.trim();
  };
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
  git("init", "-q", ".");
  write("README.md", "hello\n");
  git("commit", "-q", "-m", "first");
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
