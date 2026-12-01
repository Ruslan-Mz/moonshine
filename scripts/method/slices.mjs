#!/usr/bin/env node
// The method log's slice files and the size factor (P-ML, owner 2026-12-01; docs/method/log.md,
// "Slice files"). Each pull request adds its own file in docs/method/slices/. This script reads them
// from git at a commit, never from the working tree, orders them by when each reached main (the
// commit on main's first-parent chain that added it), and prints the size factor: the median ratio
// of actual to estimated production lines over the last five product slices, reaching into the
// frozen table of docs/method/forecast.md until five exist. Nothing it prints is committed: a
// generated table in the repository would conflict again. A problem names a file, a key, a column
// or a kind, never a cell's text.
//   node scripts/method/slices.mjs [--at <commit>]   the factor at the branch point with origin/main
//   node scripts/method/slices.mjs --forecast | --log  the tables, on demand
//   node scripts/method/slices.mjs --check             every file at HEAD (CI's job docs)
// Tests: node --test scripts/method-slices.test.mjs
import { spawnSync } from "node:child_process";
import { realpathSync } from "node:fs";
import { pathToFileURL } from "node:url";

export const sliceFolder = "docs/method/slices";
/// A capital letter first, then parts of letters and digits joined by `-`; `+` joins two adjacent
/// slices (P1-S4-4c-3+4e). So an id is a safe file name.
export const idPattern = /^[A-Z][A-Za-z0-9]*(?:-[A-Za-z0-9]+)*(?:\+[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*)*$/;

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

// docs/method/forecast.md, "Product-code slices only": hardening, publication, AM, process and
// tooling slices, with or without a phase prefix (P1-H1c), are process; DOCS- slices have no lines.
const processId = /^(?:P\d+-)?(?:H\d|PUB|AM|CHORE-|SMALL-PR-)|^P-/;

export function kindOfId(id) {
  if (/^DOCS-/.test(id)) return "docs";
  return processId.test(id) ? "process" : "product";
}

const keys = ["slice", "kind", "class", "estimate", "factor", "at", "measure", "measure_by"];
const requiredKeys = ["slice", "kind", "class", "estimate", "factor", "at"];
const sections = ["Heads", "Review", "Method log"];
const headColumns = ["Head", "Net", "Added", "Removed"];
const reviewColumns = ["Round", "Mode", "High", "Medium", "Low", "Owner"];
/// The month files' columns without Slice, which is the file (docs/method/log/2026-11.md).
export const logColumns = ["Date", "Agent", "Prompts", "Δ lines", "Accepted as-is", "Review findings", "Owner time", "Wall time", "Tokens / cost", "Notes"];

/// A calendar date that exists: `2026-02-30` is not one, though Date would roll it over.
function realDate(text) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(text)) return false;
  const date = new Date(`${text}T00:00:00Z`);
  return !Number.isNaN(date.getTime()) && date.toISOString().slice(0, 10) === text;
}

/// A table row's cells, split on pipes that are not escaped.
function cells(line) {
  const parts = line.trim().split(/(?<!\\)\|/);
  return parts.slice(1, line.trim().endsWith("|") ? -1 : undefined).map((cell) => cell.trim());
}

/// Each known `## ` section's table rows (header, then body), and the sections found twice.
function readSections(lines) {
  const found = new Map();
  const twice = [];
  let current = null;
  for (const line of lines) {
    const heading = /^(#{1,6})\s+(.*?)\s*$/.exec(line);
    if (heading) {
      current = heading[1] === "##" && sections.includes(heading[2]) ? heading[2] : null;
      if (current && found.has(current)) twice.push(current);
      if (current) found.set(current, { rows: [], ended: false });
      continue;
    }
    if (!current) continue;
    const section = found.get(current);
    if (line.trim().startsWith("|") && !section.ended) section.rows.push(cells(line));
    else if (section.rows.length > 0) section.ended = true;
  }
  return { found, twice };
}

/// The header and body of a section's table, or a problem.
function tableOf(section, name, columns, columnsText) {
  if (!section || section.rows.length < 2 || !section.rows[1].every((cell) => /^:?-+:?$/.test(cell))) return { problem: `${name}: no table` };
  const [header, , ...body] = section.rows;
  if (header.join("|") !== columns.join("|")) return { problem: `${name}: the columns are not ${columnsText}` };
  if (body.length === 0) return { problem: `${name}: no rows` };
  return { body };
}

/// One slice file: { data, problems }. `fileName` is the name inside docs/method/slices/.
export function parseSlice(fileName, raw) {
  const problems = [];
  const id = fileName.endsWith(".md") ? fileName.slice(0, -3) : null;
  const validId = id !== null && idPattern.test(id);
  if (!validId) problems.push("a file name that is not a slice id");
  const lines = raw.replace(/\r\n?/g, "\n").split("\n");
  const end = lines[0] === "---" ? lines.indexOf("---", 1) : -1;
  if (end < 0) return { data: null, problems: [...problems, "no front matter"] };

  const front = new Map();
  for (const line of lines.slice(1, end)) {
    if (line.trim() === "") continue;
    const match = /^([A-Za-z0-9_]+):[ \t]*(.*?)[ \t]*$/.exec(line);
    if (!match) problems.push("a front-matter line that is not key: value");
    else if (!keys.includes(match[1])) problems.push("an unknown key");
    else if (front.has(match[1])) problems.push(`a repeated key: ${match[1]}`);
    else front.set(match[1], match[2]);
  }
  for (const key of requiredKeys) if (!front.has(key)) problems.push(`a missing key: ${key}`);

  const kind = front.get("kind");
  const data = {
    slice: front.get("slice"),
    kind,
    class: front.get("class"),
    estimate: null,
    factor: null,
    at: front.get("at"),
    measure: front.get("measure") ?? "net",
    measureBy: front.get("measure_by") ?? null,
    heads: null,
    review: null,
    log: null,
  };
  if (front.has("slice") && data.slice !== id) problems.push("slice is not the file name");
  if (front.has("kind") && !["product", "process", "docs"].includes(kind)) problems.push("kind: not product, process or docs");
  else if (front.has("kind") && validId && kindOfId(id) !== kind) problems.push("kind does not match the slice id");
  if (front.has("class") && !["plain", "risky"].includes(data.class)) problems.push("class: not plain or risky");

  const estimate = front.get("estimate");
  if (estimate === "n/a") {
    if (kind === "product") problems.push("estimate: n/a only for a docs or process slice");
  } else if (estimate !== undefined) {
    if (kind === "docs") problems.push("estimate: a docs slice has n/a");
    else if (/^[1-9]\d{0,5}$/.test(estimate) && Number(estimate) <= 100000) data.estimate = Number(estimate);
    else problems.push("estimate: not a whole number from 1 to 100000");
  }
  const factor = front.get("factor");
  if (factor === "n/a") {
    if (kind !== "docs") problems.push("factor: n/a only for a docs slice");
  } else if (factor !== undefined) {
    if (/^\d{1,2}\.\d\d$/.test(factor) && Number(factor) > 0) data.factor = Number(factor);
    else problems.push("factor: not a number with two places");
  }
  if (front.has("at") && !/^[0-9a-f]{40}$/.test(data.at)) problems.push("at: not a 40-hex commit");

  if (!["net", "added"].includes(data.measure)) problems.push("measure: not net or added");
  if (data.measure === "added" && data.measureBy === null) problems.push("measure_by: needed with measure: added");
  if (data.measureBy !== null) {
    if (data.measure !== "added") problems.push("measure_by: only with measure: added");
    const by = /^owner (\d{4}-\d{2}-\d{2})$/.exec(data.measureBy);
    if (!by || !realDate(by[1])) problems.push("measure_by: not owner and a real date");
  }

  const { found, twice } = readSections(lines.slice(end + 1));
  for (const name of twice) problems.push(`a section twice: ${name}`);

  if (kind === "docs") {
    if (found.has("Heads")) problems.push("Heads: a docs slice has none");
  } else if (!found.has("Heads")) {
    problems.push("Heads: missing");
  } else {
    const { body, problem } = tableOf(found.get("Heads"), "Heads", headColumns, "Head, Net, Added, Removed");
    if (problem) problems.push(problem);
    else {
      data.heads = [];
      for (const [head, net, added, removed] of body) {
        if (!/^[a-z0-9]+(?:[ -][a-z0-9]+)*$/.test(head ?? "")) problems.push("Heads: a head name is not lower-case words");
        if (!/^-?\d{1,6}$/.test(net ?? "") || !/^\d{1,6}$/.test(added ?? "") || !/^\d{1,6}$/.test(removed ?? "")) {
          problems.push("Heads: a number is not a whole number");
          continue;
        }
        const row = { head, net: Number(net), added: Number(added), removed: Number(removed) };
        if (row.net !== row.added - row.removed) problems.push("Heads: Net is not Added − Removed");
        if (kind === "product" && data.measure === "net" && row.net <= 0) problems.push("Heads: Net is not above 0 (measure: net)");
        data.heads.push(row);
      }
    }
  }

  if (found.has("Review")) {
    const { body, problem } = tableOf(found.get("Review"), "Review", reviewColumns, "Round, Mode, High, Medium, Low, Owner");
    if (problem) problems.push(problem);
    else {
      data.review = [];
      body.forEach(([round, mode, ...counts], index) => {
        if (round !== String(index + 1) || index >= 3) problems.push("Review: the rounds are not 1, 2, 3 in order");
        if (!["standard", "deep"].includes(mode)) problems.push("Review: a mode is not standard or deep");
        if (counts.length !== 4 || !counts.every((count) => /^\d{1,3}$/.test(count))) {
          problems.push("Review: a count is not a whole number");
          return;
        }
        const [high, medium, low, owner] = counts.map(Number);
        data.review.push({ round: index + 1, mode, high, medium, low, owner });
      });
    }
  }

  if (!found.has("Method log")) problems.push("Method log: missing");
  else {
    const { body, problem } = tableOf(found.get("Method log"), "Method log", ["Column", "Value"], "Column, Value");
    if (problem) problems.push(problem);
    else if (body.map((row) => row[0]).join("|") !== logColumns.join("|") || !body.every((row) => row.length === 2)) {
      problems.push("Method log: the rows are not the ten log columns in order");
    } else {
      data.log = Object.fromEntries(body);
      if (!realDate(data.log.Date)) problems.push("Method log: Date is not a real date");
    }
  }
  return { data, problems: [...new Set(problems)] };
}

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
export function findingsPer100(data) {
  const first = data?.review?.[0];
  const head = data?.heads?.[0];
  if (!first || !head || measured(data, head) <= 0) return null;
  const per100 = (count) => onePlace((count * 100) / measured(data, head));
  return { all: per100(first.high + first.medium + first.low), highMedium: per100(first.high + first.medium) };
}

/// git in `cwd`, with fsmonitor, hooks and replace refs off; it throws on a failure, so a failed
/// read is never taken for an empty list.
export function makeGit(cwd) {
  return (args) => {
    const result = spawnSync("git", ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", ...args], {
      cwd,
      env: { ...process.env, GIT_NO_REPLACE_OBJECTS: "1" },
      encoding: "utf8",
      maxBuffer: 1 << 28,
    });
    if (result.status !== 0) throw new Error(`git ${args[0]} failed (exit ${result.status})`);
    return result.stdout;
  };
}

/// The slice files at `at`, newest first by when each reached main: { at, slices, problems }. Every
/// file must sit directly in the folder, be named by a slice id, have exactly one add on the
/// first-parent history and parse; otherwise it is a problem, never skipped.
export function readSlices(git, at) {
  if (git(["rev-parse", "--is-shallow-repository"]).trim() === "true") {
    return { at: null, slices: [], problems: ["the clone is shallow: the order needs the full history (git fetch --unshallow)"] };
  }
  const commit = git(["rev-parse", "--verify", "--quiet", `${at}^{commit}`]).trim();
  const problems = [];
  const files = [];
  const lowered = new Set();
  for (const entry of git(["ls-tree", "-z", commit, "--", `${sliceFolder}/`]).split("\0").filter(Boolean)) {
    const tab = entry.indexOf("\t");
    const [mode, type] = entry.slice(0, tab).split(" ");
    const path = entry.slice(tab + 1);
    const name = path.slice(sliceFolder.length + 1);
    if (type === "tree") problems.push(`${sliceFolder}/: a subfolder`);
    else if (!name.endsWith(".md") || !idPattern.test(name.slice(0, -3))) problems.push(`${sliceFolder}/: a file that is not a slice file`);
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
  const log = git(["log", "-z", "--first-parent", "--diff-merges=first-parent", "--no-renames", "--name-status", "--format=%x01%H", commit, "--", `${sliceFolder}/`]);
  const adds = new Map();
  log
    .split("\x01")
    .slice(1)
    .forEach((record, place) => {
      const fields = record.split("\0").slice(1);
      for (let index = 0; index + 1 < fields.length; index += 2) {
        if (fields[index].trim() === "A") adds.set(fields[index + 1], [...(adds.get(fields[index + 1]) ?? []), place]);
      }
    });
  const slices = [];
  for (const path of files) {
    const places = adds.get(path) ?? [];
    if (places.length !== 1) {
      problems.push(`${path}: not exactly one add on main's first-parent history`);
      continue;
    }
    const found = parseSlice(path.slice(sliceFolder.length + 1), git(["cat-file", "blob", `${commit}:${path}`]));
    for (const problem of found.problems) problems.push(`${path}: ${problem}`);
    if (found.problems.length === 0) slices.push({ data: found.data, place: places[0], path });
  }
  slices.sort((a, b) => a.place - b.place || (a.path < b.path ? -1 : 1));
  return { at: commit, slices, problems };
}

/// The factor over `slices` (newest first): the median of the five newest product ratios, then the
/// frozen list; null with fewer than five, which the frozen list rules out.
export function factorOf(slices) {
  const fromFiles = slices
    .filter((item) => item.data.kind === "product")
    .map((item) => ({ slice: item.data.slice, ratio: ratioOf(item.data), from: "file" }))
    .filter((item) => item.ratio !== null);
  const used = [...fromFiles, ...frozen.map((item) => ({ ...item, from: "frozen" }))].slice(0, 5);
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
  const git = makeGit(process.cwd());
  try {
    const where = at ?? (mode === "check" ? "HEAD" : git(["merge-base", "HEAD", "origin/main"]).trim());
    const { at: commit, slices, problems } = readSlices(git, where);
    if (problems.length > 0) {
      for (const problem of problems) console.error(problem);
      return 1;
    }
    if (mode === "check") console.log(`${slices.length} slice file${slices.length === 1 ? "" : "s"}, no problems`);
    else if (mode === "forecast") process.stdout.write(forecastTable(slices));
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
