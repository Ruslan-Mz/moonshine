// Tests for the slice files and the size factor (scripts/method/slices.mjs; P-ML, docs/method/log.md):
// node --test scripts/method-slices.test.mjs
// Each window test builds a throwaway repository whose `main` merges slice branches with --no-ff,
// as gh-post merge and the owner do. git reads no global or system config, in the tests' own calls
// and in the script's (the environment below is inherited by both). Every value is invented.
process.env.GIT_CONFIG_GLOBAL = "/dev/null";
process.env.GIT_CONFIG_NOSYSTEM = "1";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import {
  factorOf,
  findingsPer100,
  forecastTable,
  frozen,
  idPattern,
  kindOfId,
  logTable,
  makeGit,
  parseSlice,
  ratioOf,
  readSlices,
  sliceFolder,
  validId,
} from "./method/slices.mjs";

const scripts = dirname(fileURLToPath(import.meta.url));
const script = join(scripts, "method", "slices.mjs");
const marker = "Zephyrine Quolltail";
const at = "0123456789abcdef0123456789abcdef01234567";
/// The branch point a window test's files name: its repository's first commit (history() sets it),
/// since readSlices checks that `at` is a commit before the file's add (PR #86 round 1).
let historyAt = at;

const logColumns = ["Date", "Agent", "Prompts", "Δ lines", "Accepted as-is", "Review findings", "Owner time", "Wall time", "Tokens / cost", "Notes"];
const logRows = logColumns.map((column) => [column, column === "Date" ? "2026-12-01" : "n/a"]);

function table(header, rows, delimiter = "---") {
  const line = (cells) => `| ${cells.join(" | ")} |`;
  return [line(header), line(header.map(() => delimiter)), ...rows.map(line)].join("\n") + "\n";
}

/// A slice file's text. `front` adds or replaces front-matter keys (undefined drops one); `heads`,
/// `log` and `review` are rows, or null for no section.
function slice({ front = {}, heads = [["first", "120", "130", "10"]], log = logRows, review = null, extra = "" } = {}) {
  const keys = { slice: "P2-X9", kind: "product", class: "risky", estimate: "100", factor: "1.45", at: historyAt, ...front };
  const lines = Object.entries(keys)
    .filter(([, value]) => value !== undefined)
    .map(([key, value]) => `${key}: ${value}`);
  let text = `---\n${lines.join("\n")}\n---\n\n# ${keys.slice}\n\nWhat it built.\n`;
  if (heads) text += `\n## Heads\n\n${table(["Head", "Net", "Added", "Removed"], heads)}\nThe lines by file.\n`;
  if (review) text += `\n## Review\n\n${table(["Round", "Mode", "High", "Medium", "Low", "Owner"], review)}`;
  if (log) text += `\n## Method log\n\n${table(["Column", "Value"], log)}`;
  return text + extra;
}

const problemsOf = (text, name = "P2-X9.md") => parseSlice(name, text).problems;

function refuses(text, expected, name) {
  const problems = problemsOf(text, name);
  assert.ok(
    problems.some((problem) => problem.includes(expected)),
    `expected a problem with "${expected}", got ${JSON.stringify(problems)}`,
  );
  assert.ok(!problems.join("\n").includes(marker), "a problem must not print the file's text");
}

// The id and its kind (docs/method/forecast.md, "Product-code slices only").

test("the slice id is a safe file name", () => {
  for (const id of ["P-ML", "P1-S4-4c-3+4e", "U-1", "P2-X1b", "DOCS-1", "SMALL-PR-1"]) assert.ok(idPattern.test(id), id);
  for (const id of ["", "p-ml", "P ML", "P-ML.md", "../P-ML", "P-", "P--ML", "P-ML+", "Pé"]) assert.ok(!idPattern.test(id), id);
});

test("names the instructions, a reader or a tool treat specially are not slice ids, in any case", () => {
  for (const id of ["CLAUDE", "Claude", "AGENTS", "Agents", "README", "Readme", "INDEX", "Index"]) assert.ok(!validId(id), id);
  for (const id of ["P-ML", "CLAUDE-1", "README-2", "U-1"]) assert.ok(validId(id), id);
  refuses(slice({ front: { slice: "CLAUDE", kind: "product" } }), "a file name that is not a slice id", "CLAUDE.md");
});

test("the kind follows the id: process prefixes, docs, everything else product", () => {
  const expected = {
    "P-ML": "process",
    "P-GQ": "process",
    "P1-P-ML": "process",
    "P1-H1c": "process",
    "P1-H1d": "process",
    H2: "process",
    "PUB-3": "process",
    AM: "process",
    "AM-fix": "process",
    "CHORE-review-kit": "process",
    "SMALL-PR-1": "process",
    "DOCS-2": "docs",
    "P1-S4-3a": "product",
    "P2-X1b": "product",
    "U-1": "product",
    "P1-S4-4c-3+4e": "product",
  };
  for (const [id, kind] of Object.entries(expected)) assert.equal(kindOfId(id), kind, id);
});

// Parsing a file.

test("a valid product file parses, with its numbers", () => {
  const { data, problems } = parseSlice("P2-X9.md", slice({ heads: [["first", "120", "130", "10"], ["round-1", "145", "160", "15"]] }));
  assert.deepEqual(problems, []);
  assert.equal(data.slice, "P2-X9");
  assert.equal(data.kind, "product");
  assert.equal(data.estimate, 100);
  assert.equal(data.factor, 1.45);
  assert.equal(data.at, at);
  assert.equal(data.measure, "net");
  assert.deepEqual(data.heads.map((head) => [head.head, head.net, head.added, head.removed]), [["first", 120, 130, 10], ["round-1", 145, 160, 15]]);
  assert.equal(data.log.Date, "2026-12-01");
  assert.equal(ratioOf(data), 1.45);
});

test("a valid process file parses, with or without an estimate", () => {
  for (const estimate of ["30", "n/a"]) {
    assert.deepEqual(problemsOf(slice({ front: { slice: "P-ML", kind: "process", estimate } }), "P-ML.md"), []);
  }
  assert.equal(ratioOf(parseSlice("P-ML.md", slice({ front: { slice: "P-ML", kind: "process", estimate: "n/a" } })).data), null);
});

test("a valid docs file parses, with no estimate, factor or heads", () => {
  const text = slice({ front: { slice: "DOCS-3", kind: "docs", class: "plain", estimate: "n/a", factor: "n/a" }, heads: null });
  const { data, problems } = parseSlice("DOCS-3.md", text);
  assert.deepEqual(problems, []);
  assert.equal(ratioOf(data), null);
});

test("a Prettier-formatted file parses: padded cells, aligned delimiters, CRLF", () => {
  const padded = slice()
    .replace("| Head | Net | Added | Removed |", "| Head  | Net | Added | Removed |")
    .replace("| --- | --- | --- | --- |", "| :---- | --: | ----: | :-----: |")
    .replace("| first | 120 | 130 | 10 |", "| first | 120 |   130 |    10   |");
  assert.deepEqual(problemsOf(padded), []);
  assert.deepEqual(problemsOf(slice().replace(/\n/g, "\r\n")), []);
});

test("the estimate's limit, 100000, passes", () => {
  assert.deepEqual(problemsOf(slice({ front: { estimate: "100000" } })), []);
});

test("a process slice may have Net at or below 0", () => {
  for (const net of [["0", "5", "5"], ["-5", "0", "5"]]) {
    assert.deepEqual(problemsOf(slice({ front: { slice: "P-XN", kind: "process", estimate: "10" }, heads: [["first", ...net]] }), "P-XN.md"), []);
  }
});

test("only a section's first table counts", () => {
  const text = slice().replace("The lines by file.\n", `The lines by file.\n\n| ${marker} | y |\n| --- | --- |\n| 1 | 2 |\n`);
  const { data, problems } = parseSlice("P2-X9.md", text);
  assert.deepEqual(problems, []);
  assert.equal(data.heads.length, 1);
});

test("a long run of spaces parses in linear time, and a file above 64 KiB is refused", () => {
  // 30,000 spaces twice stays under the limit; 80,000 twice is above it.
  for (const [spaces, refused] of [[30_000, false], [80_000, true]]) {
    const text = slice().replace("# P2-X9", `#${" ".repeat(spaces)}x`).replace("class: risky", `class: risky${" ".repeat(spaces)}`);
    const started = performance.now();
    const problems = problemsOf(text);
    const took = performance.now() - started;
    console.log(`a slice file with ${spaces} spaces in a heading and a key: ${took.toFixed(1)} ms`);
    assert.ok(took < 2_000, `${took} ms`);
    assert.equal(problems.includes("the file is larger than 64 KiB"), refused, JSON.stringify(problems));
  }
});

test("a cell may hold an escaped pipe", () => {
  const log = logRows.map(([column, value]) => [column, column === "Notes" ? "a \\| b" : value]);
  const { data, problems } = parseSlice("P2-X9.md", slice({ log }));
  assert.deepEqual(problems, []);
  assert.equal(data.log.Notes, "a \\| b");
});

for (const [name, text, expected, file] of [
  ["no front matter", "# P2-X9\n", "no front matter"],
  ["an unclosed front matter", "---\nslice: P2-X9\n", "no front matter"],
  ["a missing key", slice({ front: { at: undefined } }), "a missing key: at"],
  ["an unknown key", slice({ extra: "" }).replace("class: risky", `class: risky\nnote${marker.replace(" ", "")}: x`), "an unknown key"],
  ["a repeated key", slice().replace("class: risky", "class: risky\nclass: plain"), "a repeated key: class"],
  ["a line that is not key: value", slice().replace("class: risky", `class: risky\n${marker}`), "a front-matter line that is not key: value"],
  ["slice not the file name", slice({ front: { slice: "P2-X8" } }), "slice is not the file name"],
  ["a file name that is not an id", slice({ front: { slice: "p2-x9" } }), "a file name that is not a slice id", "p2-x9.md"],
  ["estimate zero", slice({ front: { estimate: "0" } }), "estimate: not a whole number from 1 to 100000"],
  ["estimate negative", slice({ front: { estimate: "-5" } }), "estimate: not a whole number from 1 to 100000"],
  ["estimate fractional", slice({ front: { estimate: "12.5" } }), "estimate: not a whole number from 1 to 100000"],
  ["estimate very large", slice({ front: { estimate: "100001" } }), "estimate: not a whole number from 1 to 100000"],
  ["estimate as text", slice({ front: { estimate: marker } }), "estimate: not a whole number from 1 to 100000"],
  ["estimate n/a on a product slice", slice({ front: { estimate: "n/a" } }), "estimate: n/a only for a docs or process slice"],
  ["factor with one place", slice({ front: { factor: "1.5" } }), "factor: not a number with two places"],
  ["factor zero", slice({ front: { factor: "0.00" } }), "factor: not a number with two places"],
  ["factor n/a on a product slice", slice({ front: { factor: "n/a" } }), "factor: n/a only for a docs slice"],
  ["at short", slice({ front: { at: "abc123" } }), "at: not a 40-hex commit"],
  ["at upper case", slice({ front: { at: at.toUpperCase() } }), "at: not a 40-hex commit"],
  ["an unknown kind", slice({ front: { kind: "feature" } }), "kind: not product, process or docs"],
  ["a process id written as product", slice({ front: { slice: "P-X" } }), "kind does not match the slice id", "P-X.md"],
  ["a product id written as process", slice({ front: { kind: "process" } }), "kind does not match the slice id"],
  ["a docs id written as product", slice({ front: { slice: "DOCS-1" } }), "kind does not match the slice id", "DOCS-1.md"],
  ["a hardening id written as product", slice({ front: { slice: "P1-H1d" } }), "kind does not match the slice id", "P1-H1d.md"],
  ["an unknown class", slice({ front: { class: "safe" } }), "class: not plain or risky"],
  ["an unknown measure", slice({ front: { measure: "gross" } }), "measure: not net or added"],
  ["measure added without measure_by", slice({ front: { measure: "added" } }), "measure_by: needed with measure: added"],
  ["measure_by without measure added", slice({ front: { measure_by: "owner 2026-11-21" } }), "measure_by: only with measure: added"],
  ["measure_by not the owner", slice({ front: { measure: "added", measure_by: "author 2026-11-21" } }), "measure_by: not owner and a real date"],
  ["measure_by not a real date", slice({ front: { measure: "added", measure_by: "owner 2026-02-30" } }), "measure_by: not owner and a real date"],
  ["Net zero on a product slice measured net", slice({ heads: [["first", "0", "10", "10"]] }), "Heads: Net is not above 0 (measure: net)"],
  ["Net negative on a product slice measured net", slice({ heads: [["first", "-88", "559", "647"]] }), "Heads: Net is not above 0 (measure: net)"],
  ["no Heads on a product slice", slice({ heads: null }), "Heads: missing"],
  ["Heads on a docs slice", slice({ front: { slice: "DOCS-1", kind: "docs", estimate: "n/a", factor: "n/a" } }), "Heads: a docs slice has none", "DOCS-1.md"],
  ["Heads with no rows", slice({ heads: [] }), "Heads: no rows"],
  ["a docs slice with a numeric estimate", slice({ front: { slice: "DOCS-1", kind: "docs", estimate: "10", factor: "n/a" }, heads: null }), "estimate: a docs slice has n/a", "DOCS-1.md"],
  ["a docs slice with a numeric factor", slice({ front: { slice: "DOCS-1", kind: "docs", estimate: "n/a", factor: "1.45" }, heads: null }), "factor: a docs slice has n/a", "DOCS-1.md"],
  ["Heads with a fifth cell", slice({ heads: [["first", "120", "130", "10", "x"]] }), "Heads: a row does not have four cells"],
  ["Heads with three cells", slice({ heads: [["first", "120", "130"]] }), "Heads: a row does not have four cells"],
  ["a head name outside the list", slice({ heads: [["second", "120", "130", "10"]] }), "Heads: a head name is not first, round-<n>, round-<n> decisions or final"],
  ["heads out of order", slice({ heads: [["round-1", "120", "130", "10"], ["first", "110", "120", "10"]] }), "Heads: the heads are not in order"],
  ["Review with five cells", slice({ review: [["1", "deep", "0", "1", "2"]] }), "Review: a row does not have six cells"],
  ["Review with seven cells", slice({ review: [["1", "deep", "0", "1", "2", "0", "9"]] }), "Review: a row does not have six cells"],
  ["Review with more owner findings than findings", slice({ review: [["1", "deep", "0", "1", "0", "2"]] }), "Review: Owner is more than High + Medium + Low"],
  ["a file above 64 KiB", slice({ extra: `\n${"x".repeat(70_000)}\n` }), "the file is larger than 64 KiB"],
  ["Heads with an unknown column", slice().replace("| Head | Net | Added | Removed |", "| Head | Net | Added | Gone |"), "Heads: the columns are not Head, Net, Added, Removed"],
  ["Heads with a non-integer", slice({ heads: [["first", "12.5", "13", "0.5"]] }), "Heads: a number is not a whole number"],
  ["Heads with a negative Added", slice({ heads: [["first", "5", "-5", "-10"]] }), "Heads: a number is not a whole number"],
  ["Heads whose Net is not Added − Removed", slice({ heads: [["first", "120", "130", "5"]] }), "Heads: Net is not Added − Removed"],
  ["Heads with an empty head name", slice({ heads: [["", "120", "130", "10"]] }), "Heads: a head name is not first, round-<n>, round-<n> decisions or final"],
  ["no Method log", slice({ log: null }), "Method log: missing"],
  ["Method log with other columns", slice().replace("| Column | Value |", "| Key | Value |"), "Method log: the columns are not Column, Value"],
  ["Method log missing a row", slice({ log: logRows.slice(1) }), "Method log: the rows are not the ten log columns in order"],
  ["Method log with an extra row", slice({ log: [...logRows, ["Extra", "x"]] }), "Method log: the rows are not the ten log columns in order"],
  ["Method log reordered", slice({ log: [logRows[1], logRows[0], ...logRows.slice(2)] }), "Method log: the rows are not the ten log columns in order"],
  ["Method log with a rolled-over date", slice({ log: [["Date", "2026-02-30"], ...logRows.slice(1)] }), "Method log: Date is not a real date"],
  ["Method log with a text date", slice({ log: [["Date", marker], ...logRows.slice(1)] }), "Method log: Date is not a real date"],
  ["a section twice", slice() + "\n## Heads\n\n" + table(["Head", "Net", "Added", "Removed"], [["final", "120", "130", "10"]]), "a section twice: Heads"],
  ["Review with other columns", slice({ review: [["1", "deep", "0", "1", "2", "0"]] }).replace("| Round | Mode |", "| Pass | Mode |"), "Review: the columns are not Round, Mode, High, Medium, Low, Owner"],
  ["Review rounds out of order", slice({ review: [["2", "deep", "0", "0", "0", "0"]] }), "Review: the rounds are not 1, 2, 3 in order"],
  ["Review with four rounds", slice({ review: ["1", "2", "3", "4"].map((round) => [round, "standard", "0", "0", "0", "0"]) }), "Review: the rounds are not 1, 2, 3 in order"],
  ["Review with an unknown mode", slice({ review: [["1", "quick", "0", "0", "0", "0"]] }), "Review: a mode is not standard or deep"],
  ["Review with a negative count", slice({ review: [["1", "deep", "-1", "0", "0", "0"]] }), "Review: a count is not a whole number"],
  ["Review with no rows", slice({ review: [] }), "Review: no rows"],
]) {
  test(`a slice file is refused: ${name}`, () => refuses(text, expected, file));
}

test("a problem never prints a cell's text", () => {
  const log = logRows.map(([column, value]) => [column, column === "Notes" ? marker : value]);
  const text = slice({ front: { estimate: marker, factor: marker, at: marker, kind: marker, class: marker }, heads: [[marker, marker, "1", "0"]], log });
  const problems = problemsOf(text);
  assert.ok(problems.length >= 5, JSON.stringify(problems));
  assert.ok(!problems.join("\n").includes(marker));
  assert.ok(!problems.join("\n").includes("Zephyrine"));
});

// The measures.

test("the ratio is the last head's Net over the estimate, to two places", () => {
  const data = parseSlice("P2-X9.md", slice({ front: { estimate: "555" }, heads: [["first", "794", "813", "19"], ["round-1", "810", "835", "25"]] })).data;
  assert.equal(ratioOf(data), 1.46);
});

test("measure: added, by the owner, uses the last head's Added", () => {
  const text = slice({ front: { estimate: "365", measure: "added", measure_by: "owner 2026-11-21" }, heads: [["first", "88", "647", "559"]] });
  const { data, problems } = parseSlice("P2-X9.md", text);
  assert.deepEqual(problems, []);
  assert.equal(ratioOf(data), 1.77);
});

test("confirmed findings per 100 lines come from round 1 over the first head", () => {
  const review = [["1", "deep", "1", "2", "3", "1"], ["2", "standard", "0", "0", "1", "0"]];
  const data = parseSlice("P2-X9.md", slice({ heads: [["first", "120", "130", "10"], ["round-1", "150", "160", "10"]], review })).data;
  assert.deepEqual(findingsPer100(data), { all: 5, highMedium: 2.5 });
  assert.equal(findingsPer100(parseSlice("P2-X9.md", slice()).data), null);
});

// The frozen list (decision 3; owner answer 2): the five newest product rows of the frozen table.

test("the frozen list is the five newest product ratios of the frozen table", () => {
  const text = readFileSync(join(scripts, "..", "docs", "method", "forecast.md"), "utf8");
  const lines = text.split("\n");
  const start = lines.findIndex((line) => line.startsWith("| Slice (method log) |"));
  assert.ok(start >= 0, "the frozen table is in forecast.md");
  const derived = [];
  for (const line of lines.slice(start + 2)) {
    if (!line.startsWith("|")) break;
    const cells = line.split("|").slice(1, -1).map((cell) => cell.trim());
    const [id, , , factor] = cells;
    if (kindOfId(id) !== "product" || factor.includes("excluded")) continue;
    derived.push({ slice: id, ratio: Number(/^\d+\.\d+/.exec(factor)[0]) });
    if (derived.length === 5) break;
  }
  assert.equal(derived.length, 5, "the frozen table holds five product rows");
  assert.deepEqual(frozen, derived);
});

// The window, from git history.

function history() {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "method-")));
  const env = { ...process.env, GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1" };
  const repo = { root, cwd: join(root, "work"), env, clock: 1_800_000_000 };
  mkdirSync(repo.cwd);
  repo.git = (...args) => {
    repo.clock += 60;
    const date = `${repo.clock} +0000`;
    const result = spawnSync("git", ["-c", "user.name=T", "-c", "user.email=t@example.invalid", "-c", "init.defaultBranch=main", ...args], {
      cwd: repo.cwd,
      env: { ...env, GIT_AUTHOR_DATE: date, GIT_COMMITTER_DATE: date, ...repo.dates },
      encoding: "utf8",
    });
    assert.equal(result.status, 0, `git ${args.join(" ")}\n${result.stderr}`);
    return result.stdout;
  };
  repo.write = (path, text) => {
    mkdirSync(dirname(join(repo.cwd, path)), { recursive: true });
    writeFileSync(join(repo.cwd, path), text);
    repo.git("add", "--", path);
  };
  /// A branch from main that adds the files, merged into main with --no-ff.
  repo.merge = (branch, files) => {
    repo.git("switch", "-q", "-c", branch, "main");
    for (const [path, text] of Object.entries(files)) repo.write(path, text);
    repo.git("commit", "-q", "-m", `add ${branch}`);
    repo.git("switch", "-q", "main");
    repo.git("merge", "-q", "--no-ff", "-m", `merge ${branch}`, branch);
  };
  repo.git("init", "-q", ".");
  repo.write("README.md", "hello\n");
  repo.git("commit", "-q", "-m", "first");
  historyAt = repo.git("rev-parse", "HEAD").trim();
  repo.read = (at = "main") => readSlices(makeGit(repo.cwd), at);
  return repo;
}

const product = (id, net, estimate = 100) =>
  slice({ front: { slice: id, estimate: String(estimate) }, heads: [["first", String(net), String(net), "0"]] });
const file = (id) => `${sliceFolder}/${id}.md`;

test("with no slice files the factor is the frozen five's median, 1.45", () => {
  const { slices, problems } = history().read();
  assert.deepEqual(problems, []);
  const { factor, used } = factorOf(slices);
  assert.equal(factor, 1.45);
  assert.deepEqual(used.map((item) => item.from), ["frozen", "frozen", "frozen", "frozen", "frozen"]);
  assert.deepEqual(used.map((item) => item.slice), frozen.map((item) => item.slice));
});

test("merged product slices take the newest places, then the frozen list", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100) });
  repo.merge("b", { [file("P2-XB")]: product("P2-XB", 300) });
  const { slices, problems } = repo.read();
  assert.deepEqual(problems, []);
  const { factor, used } = factorOf(slices);
  assert.deepEqual(used.map((item) => item.slice), ["P2-XB", "P2-XA", ...frozen.slice(0, 3).map((item) => item.slice)]);
  assert.deepEqual(used.map((item) => item.from), ["file", "file", "frozen", "frozen", "frozen"]);
  // 3.00, 1.00, 1.46, 1.15, 1.45: the median is 1.45.
  assert.equal(factor, 1.45);
});

test("a slice file with a frozen id takes the frozen ratio's place, never both", () => {
  const repo = history();
  repo.merge("a", { [file("P2-X1b")]: product("P2-X1b", 200) });
  const { used } = factorOf(repo.read().slices);
  assert.deepEqual(used.map((item) => `${item.slice} ${item.from}`), ["P2-X1b file", ...frozen.slice(1).map((item) => `${item.slice} frozen`)]);
});

test("a corrected file keeps the place of the commit that added it, and is read as corrected", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100) });
  repo.merge("b", { [file("P2-XB")]: product("P2-XB", 300) });
  repo.merge("fix", { [file("P2-XA")]: product("P2-XA", 120) });
  const { slices, problems } = repo.read();
  assert.deepEqual(problems, []);
  assert.deepEqual(slices.map((item) => `${item.data.slice} ${ratioOf(item.data)}`), ["P2-XB 3", "P2-XA 1.2"]);
});

test("a file whose branch point is not a commit before its add is refused", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: slice({ front: { slice: "P2-XA", at } }) });
  const { problems } = repo.read();
  assert.ok(problems.some((problem) => problem === `${file("P2-XA")}: at: not a commit before the file was added`), JSON.stringify(problems));
});

for (const [name, mode] of [["an executable", "100755"], ["a symbolic link", "120000"]]) {
  test(`a slice file that is ${name} is refused`, () => {
    const repo = history();
    repo.git("switch", "-q", "-c", "a", "main");
    const blob = spawnSync("git", ["hash-object", "-w", "--stdin"], { cwd: repo.cwd, env: repo.env, input: product("P2-XA", 100), encoding: "utf8" }).stdout.trim();
    repo.git("update-index", "--add", "--cacheinfo", `${mode},${blob},${file("P2-XA")}`);
    repo.git("commit", "-q", "-m", "a");
    repo.git("switch", "-q", "main");
    repo.git("merge", "-q", "--no-ff", "-m", "merge a", "a");
    const { problems } = repo.read();
    assert.ok(problems.includes(`${file("P2-XA")}: not a plain file`), JSON.stringify(problems));
  });
}

test("five product slices or more leave the frozen list out", () => {
  const repo = history();
  for (const [index, net] of [200, 210, 220, 230, 240, 250].entries()) {
    repo.merge(`s${index}`, { [file(`P2-S${index}`)]: product(`P2-S${index}`, net) });
  }
  const { factor, used } = factorOf(repo.read().slices);
  assert.deepEqual(used.map((item) => item.slice), ["P2-S5", "P2-S4", "P2-S3", "P2-S2", "P2-S1"]);
  assert.equal(factor, 2.3);
});

test("process and docs slices are skipped", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 300) });
  repo.merge("p", { [file("P-XP")]: slice({ front: { slice: "P-XP", kind: "process", estimate: "10" }, heads: [["first", "90", "90", "0"]] }) });
  repo.merge("d", { [file("DOCS-9")]: slice({ front: { slice: "DOCS-9", kind: "docs", class: "plain", estimate: "n/a", factor: "n/a" }, heads: null }) });
  const { slices, problems } = repo.read();
  assert.deepEqual(problems, []);
  assert.equal(slices.length, 3);
  assert.deepEqual(factorOf(slices).used.map((item) => item.slice).slice(0, 2), ["P2-XA", frozen[0].slice]);
});

test("the order is the merge order on main, not commit time or name", () => {
  const repo = history();
  // B is committed first, A second; A merges first, B second: B is the newer.
  repo.git("switch", "-q", "-c", "b", "main");
  repo.write(file("P2-XB"), product("P2-XB", 300));
  repo.git("commit", "-q", "-m", "add b");
  repo.git("switch", "-q", "-c", "a", "main");
  repo.write(file("P2-XA"), product("P2-XA", 100));
  repo.git("commit", "-q", "-m", "add a");
  repo.git("switch", "-q", "main");
  repo.git("merge", "-q", "--no-ff", "-m", "merge a", "a");
  repo.git("merge", "-q", "--no-ff", "-m", "merge b", "b");
  assert.deepEqual(repo.read().slices.map((item) => item.data.slice), ["P2-XB", "P2-XA"]);
});

test("a branch's own unmerged file does not count at main", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100) });
  repo.git("switch", "-q", "-c", "own", "main");
  repo.write(file("P2-XO"), product("P2-XO", 900));
  repo.git("commit", "-q", "-m", "own");
  assert.deepEqual(repo.read("main").slices.map((item) => item.data.slice), ["P2-XA"]);
  assert.deepEqual(repo.read("HEAD").slices.map((item) => item.data.slice), ["P2-XO", "P2-XA"]);
});

test("a file that does not parse is a problem, not skipped", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100).replace("estimate: 100", "estimate: lots") });
  const { problems } = repo.read();
  assert.ok(problems.some((problem) => problem.startsWith(`${file("P2-XA")}: estimate`)), JSON.stringify(problems));
});

for (const [name, files, expected] of [
  ["a subfolder", { [`${sliceFolder}/x/P2-XA.md`]: product("P2-XA", 100) }, "a subfolder"],
  ["a file that is not Markdown", { [`${sliceFolder}/P2-XA.txt`]: "x\n" }, "not a slice file"],
  ["a name that is not an id", { [`${sliceFolder}/P2 XA.md`]: product("P2-XA", 100) }, "not a slice file"],
]) {
  test(`the folder is refused: ${name}`, () => {
    const repo = history();
    repo.merge("a", files);
    const { problems } = repo.read();
    assert.ok(problems.some((problem) => problem.includes(expected)), JSON.stringify(problems));
  });
}

test("two names that differ only in case are refused", () => {
  const repo = history();
  repo.git("switch", "-q", "-c", "a", "main");
  for (const id of ["P2-XA", "P2-Xa"]) {
    const blob = spawnSync("git", ["hash-object", "-w", "--stdin"], { cwd: repo.cwd, env: repo.env, input: product(id, 100), encoding: "utf8" }).stdout.trim();
    repo.git("update-index", "--add", "--cacheinfo", `100644,${blob},${file(id)}`);
  }
  repo.git("commit", "-q", "-m", "two");
  repo.git("switch", "-q", "main");
  repo.git("merge", "-q", "--no-ff", "-m", "merge a", "a");
  const { problems } = repo.read();
  assert.ok(problems.some((problem) => problem.includes("differ only in case")), JSON.stringify(problems));
});

test("a file added twice on main's first-parent history is refused", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100) });
  repo.git("rm", "-q", "--", file("P2-XA"));
  repo.git("commit", "-q", "-m", "remove");
  repo.write(file("P2-XA"), product("P2-XA", 120));
  repo.git("commit", "-q", "-m", "again");
  const { problems } = repo.read();
  assert.ok(problems.some((problem) => problem.includes("not exactly one add")), JSON.stringify(problems));
});

test("a shallow clone is refused", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100) });
  const shallow = join(repo.root, "shallow");
  const result = spawnSync("git", ["clone", "-q", "--depth", "1", `file://${repo.cwd}`, shallow], { env: repo.env, encoding: "utf8" });
  assert.equal(result.status, 0, result.stderr);
  const { problems } = readSlices(makeGit(shallow), "HEAD");
  assert.ok(problems.some((problem) => problem.includes("full history")), JSON.stringify(problems));
});

test("a git failure throws, never an empty list", () => {
  const repo = history();
  assert.throws(() => readSlices(makeGit(repo.cwd), "no-such-ref"), /git/);
});

// The tables on demand.

test("--forecast lists every file newest first; --log oldest first, with the Slice column back", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100) });
  repo.merge("p", { [file("P-XP")]: slice({ front: { slice: "P-XP", kind: "process", estimate: "10" }, heads: [["first", "12", "12", "0"]] }) });
  const { slices } = repo.read();
  const forecast = forecastTable(slices).split("\n").filter((line) => line.startsWith("| "));
  assert.equal(forecast.length, 3);
  assert.match(forecast[1], /^\| P-XP \| process \| 10 \| first 12 \| 1\.20 \| excluded/);
  assert.match(forecast[2], /^\| P2-XA \| product \| 100 \| first 100 \| 1\.00 \| counted/);
  const log = logTable(slices).split("\n").filter((line) => line.startsWith("| "));
  assert.equal(log[0], `| Date | Slice | ${logColumns.slice(1).join(" | ")} |`);
  assert.match(log[1], /^\| 2026-12-01 \| P2-XA \|/);
  assert.match(log[2], /^\| 2026-12-01 \| P-XP \|/);
});

test("--forecast prints round 1's confirmed findings per 100 lines, all severities, then High + Medium", () => {
  const repo = history();
  const review = [["1", "deep", "1", "2", "3", "1"]];
  repo.merge("a", { [file("P2-XA")]: slice({ front: { slice: "P2-XA" }, heads: [["first", "120", "130", "10"]], review }) });
  const row = forecastTable(repo.read().slices).split("\n")[2];
  assert.match(row, /\| 5\.0 \| 2\.5 \|$/);
});

// PR #93 round 1 (owner): the rate is for product slices only. A process slice's lines are few and
// mostly not production code, so its rate says nothing about review quality at size.
test("--forecast prints n/a per 100 for a process slice, though it had a review", () => {
  const review = [["1", "deep", "1", "2", "3", "1"]];
  const process = parseSlice("P-XP.md", slice({ front: { slice: "P-XP", kind: "process", estimate: "10" }, heads: [["first", "12", "12", "0"]], review }));
  assert.deepEqual(process.problems, []);
  assert.equal(findingsPer100(process.data), null);
  const repo = history();
  repo.merge("p", { [file("P-XP")]: slice({ front: { slice: "P-XP", kind: "process", estimate: "10" }, heads: [["first", "12", "12", "0"]], review }) });
  const row = forecastTable(repo.read().slices).split("\n")[2];
  assert.match(row, /^\| P-XP \| process \|.*\| n\/a \| n\/a \|$/);
});

// The command line.

const cliEnv = { ...process.env, GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1" };
const cli = (cwd, ...args) => spawnSync(process.execPath, [script, ...args], { cwd, env: cliEnv, encoding: "utf8" });

test("the command prints the factor and the five ratios at a commit", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100) });
  const result = cli(repo.cwd, "--at", "main");
  assert.equal(result.status, 0, result.stderr);
  assert.match(result.stdout, /^Size factor at [0-9a-f]{40}: 1\.45$/m);
  assert.match(result.stdout, /^ {2}P2-XA 1\.00 \(file\)$/m);
  assert.match(result.stdout, /^ {2}P2-X1b 1\.46 \(frozen\)$/m);
});

test("the command's default is the branch point with origin/main", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100) });
  const main = repo.git("rev-parse", "main").trim();
  repo.git("update-ref", "refs/remotes/origin/main", main);
  repo.git("switch", "-q", "-c", "own", "main");
  repo.write(file("P2-XO"), product("P2-XO", 900));
  repo.git("commit", "-q", "-m", "own");
  const result = cli(repo.cwd);
  assert.equal(result.status, 0, result.stderr);
  assert.match(result.stdout, new RegExp(`^Size factor at ${main}: 1\\.45$`, "m"));
  assert.doesNotMatch(result.stdout, /P2-XO/);
});

test("--check passes clean files and exits 1 naming each problem", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100) });
  const clean = cli(repo.cwd, "--check");
  assert.equal(clean.status, 0, clean.stderr);
  assert.match(clean.stdout, /1 slice file, no problems/);
  repo.merge("b", { [file("P2-XB")]: product("P2-XB", 100).replace("class: risky", "class: maybe") });
  const broken = cli(repo.cwd, "--check");
  assert.equal(broken.status, 1);
  assert.match(broken.stderr, new RegExp(`${file("P2-XB")}: class: not plain or risky`));
});

test("--check reads the whole folder from a subfolder of the checkout", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100) });
  const result = cli(join(repo.cwd, "docs"), "--check");
  assert.equal(result.status, 0, result.stderr);
  assert.match(result.stdout, /1 slice file, no problems/);
});

test("--check with no slice file is a failure, never a pass", () => {
  const result = cli(history().cwd, "--check");
  assert.equal(result.status, 1);
  assert.match(result.stderr, /no slice file/);
});

test("the factor refuses to print over a broken file or a failed git", () => {
  const repo = history();
  repo.merge("a", { [file("P2-XA")]: product("P2-XA", 100).replace("estimate: 100", "estimate: lots") });
  const broken = cli(repo.cwd, "--at", "main");
  assert.equal(broken.status, 1);
  assert.doesNotMatch(broken.stdout, /Size factor/);
  const failed = cli(repo.cwd, "--at", "no-such-ref");
  assert.equal(failed.status, 1);
  assert.doesNotMatch(failed.stdout, /Size factor/);
});

test("an unknown option is refused", () => {
  const result = cli(history().cwd, "--write");
  assert.equal(result.status, 2);
});
