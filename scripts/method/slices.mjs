#!/usr/bin/env node
// The method log's slice files and the size factor (P-ML, owner 2026-12-01; docs/method/log.md,
// "Slice files"). Each pull request adds its own file in docs/method/slices/. This script reads them
// from git at a commit, never from the working tree, orders them by when each reached main (the
// commit on main's first-parent chain that added it), and prints the size factor: the median ratio
// of actual to estimated production lines over the last five product slices, reaching into the
// frozen table of docs/method/forecast.md until five exist. Nothing it prints is committed: a
// generated table in the repository would conflict again. A problem names a file, a key, a column
// or a kind, never a cell's text. The parse is scripts/guard/slice-file.mjs, which gh-post merge
// reads too.
//   node scripts/method/slices.mjs [--at <commit>]   the factor at the branch point with origin/main
//   node scripts/method/slices.mjs --forecast | --log  the tables, on demand
//   node scripts/method/slices.mjs --check             every file at HEAD (CI's job docs)
// It runs from any folder of the checkout. Tests: node --test scripts/method-slices.test.mjs
import { spawnSync } from "node:child_process";
import { realpathSync } from "node:fs";
import { pathToFileURL } from "node:url";
import { headRank, idPattern, kindOfId, logColumns, parseSlice, sliceFolder, sliceIdOf, validId } from "../guard/slice-file.mjs";

export { headRank, idPattern, kindOfId, logColumns, parseSlice, sliceFolder, sliceIdOf, validId };

/// The five newest product ratios of the frozen table (docs/method/forecast.md, newest first), which
/// the window reaches into until five product slice files have merged. Never edited: the test pins
/// it against the table (owner, 2026-12-01).
export const frozen = [
  { slice: "P2-X1b", ratio: 1.46 },
  { slice: "U-1", ratio: 1.15 },
  { slice: "P2-LT2a", ratio: 1.45 },
  { slice: "P2-X1a", ratio: 1.45 },
  { slice: "P2-X2", ratio: 1.54 },
];

const twoPlaces = (value) => Math.round(value * 100) / 100;
const onePlace = (value) => Math.round(value * 10) / 10;
const measured = (data, head) => (data.measure === "added" ? head.added : head.net);

/// The last head's lines (Net, or Added when the owner said so) over the estimate, to two places;
/// null for a docs slice or one without an estimate.
export function ratioOf(data) {
  if (!data || data.kind === "docs" || data.estimate === null || !data.heads?.length) return null;
  return twoPlaces(measured(data, data.heads.at(-1)) / data.estimate);
}

/// Round 1's confirmed findings per 100 production lines of the first head (the head that went to
/// review), all severities and High + Medium (docs/method/forecast.md, "Measured from now on").
/// Product slices only (PR #93 round 1, owner): null, printed n/a, for process and docs slices.
export function findingsPer100(data) {
  if (data?.kind !== "product") return null;
  const first = data?.review?.[0];
  const head = data?.heads?.[0];
  if (!first || !head || measured(data, head) <= 0) return null;
  const per100 = (count) => onePlace((count * 100) / measured(data, head));
  return { all: per100(first.high + first.medium + first.low), highMedium: per100(first.high + first.medium) };
}

/// git in `cwd`, with fsmonitor, hooks and replace refs off; it throws on a failure, so a failed
/// read is never taken for an empty list. `git.ok(args)` is a yes/no question (exit 0 or 1).
export function makeGit(cwd) {
  const run = (args) =>
    spawnSync("git", ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", ...args], {
      cwd,
      env: { ...process.env, GIT_NO_REPLACE_OBJECTS: "1" },
      encoding: "utf8",
      maxBuffer: 1 << 28,
    });
  const git = (args) => {
    const result = run(args);
    if (result.status !== 0) throw new Error(`git ${args[0]} failed (exit ${result.status})`);
    return result.stdout;
  };
  git.ok = (args) => run(args).status === 0;
  return git;
}

/// The slice files at `at`, newest first by when each reached main: { at, slices, problems }. Every
/// file must sit directly in the folder, be named by a slice id, have exactly one add on the
/// first-parent history, name a branch point (`at`) that is a commit before that add, and parse;
/// otherwise it is a problem, never skipped. A corrected file keeps its add's place.
export function readSlices(git, at) {
  if (git(["rev-parse", "--is-shallow-repository"]).trim() === "true") {
    return { at: null, slices: [], problems: ["the clone is shallow: the order needs the full history (git fetch --unshallow)"] };
  }
  const commit = git(["rev-parse", "--verify", "--quiet", `${at}^{commit}`]).trim();
  const problems = [];
  const files = [];
  const lowered = new Set();
  for (const entry of git(["ls-tree", "-z", "--full-tree", commit, "--", `${sliceFolder}/`]).split("\0").filter(Boolean)) {
    const tab = entry.indexOf("\t");
    const [mode, type] = entry.slice(0, tab).split(" ");
    const path = entry.slice(tab + 1);
    const name = path.slice(sliceFolder.length + 1);
    if (type === "tree") problems.push(`${sliceFolder}/: a subfolder`);
    else if (!name.endsWith(".md") || !validId(name.slice(0, -3))) problems.push(`${sliceFolder}/: a file that is not a slice file`);
    else if (type !== "blob" || mode !== "100644") problems.push(`${path}: not a plain file`);
    else {
      if (lowered.has(name.toLowerCase())) problems.push(`${path}: two slice files differ only in case`);
      lowered.add(name.toLowerCase());
      files.push(path);
    }
  }
  // One record per first-parent commit that touched the folder, newest first: "\x01<hash>\0", then
  // "\n<status>\0<path>\0" pairs. A merge is diffed against its first parent, so a PR's file is
  // added by its merge commit.
  const log = git(["log", "-z", "--first-parent", "--diff-merges=first-parent", "--no-renames", "--name-status", "--format=%x01%H", commit, "--", `:(top)${sliceFolder}/`]);
  const adds = new Map();
  log
    .split("\x01")
    .slice(1)
    .forEach((record, place) => {
      const [hash, ...fields] = record.split("\0");
      for (let index = 0; index + 1 < fields.length; index += 2) {
        if (fields[index].trim() === "A") adds.set(fields[index + 1], [...(adds.get(fields[index + 1]) ?? []), { place, hash }]);
      }
    });
  const slices = [];
  for (const path of files) {
    const added = adds.get(path) ?? [];
    if (added.length !== 1) {
      problems.push(`${path}: not exactly one add on main's first-parent history`);
      continue;
    }
    const found = parseSlice(path.slice(sliceFolder.length + 1), git(["cat-file", "blob", `${commit}:${path}`]));
    for (const problem of found.problems) problems.push(`${path}: ${problem}`);
    if (found.problems.length > 0) continue;
    if (!git.ok(["merge-base", "--is-ancestor", found.data.at, added[0].hash])) {
      problems.push(`${path}: at: not a commit before the file was added`);
      continue;
    }
    slices.push({ data: found.data, place: added[0].place, path });
  }
  slices.sort((a, b) => a.place - b.place || (a.path < b.path ? -1 : 1));
  return { at: commit, slices, problems };
}

/// The factor over `slices` (newest first): the median of the five newest product ratios, then the
/// frozen list, never a frozen ratio whose slice has a file too; null with fewer than five, which the
/// frozen list rules out.
export function factorOf(slices) {
  const fromFiles = slices
    .filter((item) => item.data.kind === "product")
    .map((item) => ({ slice: item.data.slice, ratio: ratioOf(item.data), from: "file" }))
    .filter((item) => item.ratio !== null);
  const filed = new Set(fromFiles.map((item) => item.slice));
  const fromTable = frozen.filter((item) => !filed.has(item.slice)).map((item) => ({ ...item, from: "frozen" }));
  const used = [...fromFiles, ...fromTable].slice(0, 5);
  if (used.length < 5) return { factor: null, used };
  return { factor: used.map((item) => item.ratio).sort((a, b) => a - b)[2], used };
}

const row = (values) => `| ${values.join(" | ")} |`;
const delimiter = (count) => `|${"---|".repeat(count)}`;
const number = (value, places) => (value === null || value === undefined ? "n/a" : value.toFixed(places));

/// The forecast table, newest first: each slice's estimate, heads, ratio, whether the median counts
/// it, and round 1's confirmed findings per 100 production lines.
export function forecastTable(slices) {
  const header = ["Slice", "Kind", "Estimate", "Heads", "Ratio", "Median", "Confirmed per 100", "High + Medium per 100"];
  const lines = [row(header), delimiter(header.length)];
  for (const { data } of slices) {
    const heads = data.heads ? data.heads.map((head) => `${head.head} ${measured(data, head)}`).join(" · ") : "n/a";
    const per100 = findingsPer100(data);
    lines.push(
      row([
        data.slice,
        data.kind,
        data.estimate ?? "n/a",
        data.measure === "added" ? `${heads} (added, ${data.measureBy})` : heads,
        number(ratioOf(data), 2),
        data.kind === "product" ? "counted" : `excluded (${data.kind})`,
        number(per100?.all, 1),
        number(per100?.highMedium, 1),
      ]),
    );
  }
  return lines.join("\n") + "\n";
}

/// The method log, oldest first, in the month files' columns.
export function logTable(slices) {
  const header = [logColumns[0], "Slice", ...logColumns.slice(1)];
  const lines = [row(header), delimiter(header.length)];
  for (const { data } of [...slices].reverse()) lines.push(row([data.log.Date, data.slice, ...logColumns.slice(1).map((column) => data.log[column])]));
  return lines.join("\n") + "\n";
}

function main(argv) {
  let at = null;
  let mode = "factor";
  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index];
    if (arg === "--at" && at === null && index + 1 < argv.length && !argv[index + 1].startsWith("-")) at = argv[++index];
    else if (["--forecast", "--log", "--check"].includes(arg) && mode === "factor") mode = arg.slice(2);
    else {
      console.error("usage: node scripts/method/slices.mjs [--at <commit>] [--forecast | --log | --check]");
      return 2;
    }
  }
  try {
    // The repository's root, so a call from a subfolder reads the whole folder (PR #86 round 1).
    const git = makeGit(makeGit(process.cwd())(["rev-parse", "--show-toplevel"]).trim());
    const where = at ?? (mode === "check" ? "HEAD" : git(["merge-base", "HEAD", "origin/main"]).trim());
    const { at: commit, slices, problems } = readSlices(git, where);
    if (problems.length > 0) {
      for (const problem of problems) console.error(problem);
      return 1;
    }
    if (mode === "check") {
      if (slices.length === 0) {
        console.error(`no slice file in ${sliceFolder}/ at the commit checked`);
        return 1;
      }
      console.log(`${slices.length} slice file${slices.length === 1 ? "" : "s"}, no problems`);
    } else if (mode === "forecast") process.stdout.write(forecastTable(slices));
    else if (mode === "log") process.stdout.write(logTable(slices));
    else {
      const { factor, used } = factorOf(slices);
      if (factor === null) console.log("No size factor: double the estimate (CLAUDE.md, Sizing a slice).");
      else console.log(`Size factor at ${commit}: ${factor.toFixed(2)}`);
      for (const item of used) console.log(`  ${item.slice} ${item.ratio.toFixed(2)} (${item.from})`);
    }
    return 0;
  } catch (error) {
    console.error(`slices: ${error.message}`);
    return 1;
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(realpathSync(process.argv[1])).href) process.exitCode = main(process.argv.slice(2));
