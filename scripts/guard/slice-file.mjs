// One method slice file (P-ML; docs/method/log.md, "Slice files"): its id, its kind and its parse.
// In the guard because gh-post merge reads the PR's own file (PR #86 round 1, owner), so the
// installer installs it with merge.mjs; scripts/method/slices.mjs and check-pr.mjs import it from
// here. A problem names a key, a column or a kind, never a cell's text. Every pattern is linear: a
// file above 64 KiB is refused before any is tried.
// Tests: node --test scripts/method-slices.test.mjs scripts/gh-merge.test.mjs

export const sliceFolder = "docs/method/slices";
/// A capital letter first, then parts of letters and digits joined by `-`; `+` joins two adjacent
/// slices (P1-S4-4c-3+4e).
export const idPattern = /^[A-Z][A-Za-z0-9]*(?:-[A-Za-z0-9]+)*(?:\+[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*)*$/;
// Names the instructions, a reader or a tool treat specially (PR #86 round 1).
const reserved = /^(?:claude|agents|readme|index)$/i;
const maxBytes = 64 * 1024;

/// An id that is a safe slice file name.
export function validId(id) {
  return typeof id === "string" && idPattern.test(id) && !reserved.test(id);
}

// docs/method/forecast.md, "Product-code slices only": hardening, publication, AM, process and
// tooling slices, each with or without a phase prefix (P1-H1c, P1-P-ML), are process; DOCS- slices
// have no lines.
const processId = /^(?:P\d+-)?(?:H\d|PUB|AM|CHORE-|SMALL-PR-|P-)/;

export function kindOfId(id) {
  if (/^DOCS-/.test(id)) return "docs";
  return processId.test(id) ? "process" : "product";
}

/// The id on a PR body's one `Slice: <id>` line (CR stripped, counted in any case, as gh-post
/// merge reads `Class:`): { id } or { problem }.
export function sliceIdOf(body) {
  const lines = (typeof body === "string" ? body : "").replace(/\r/g, "").split("\n").filter((line) => /^\s*slice\s*:/i.test(line));
  if (lines.length === 0) return { problem: "the body has no line `Slice: <id>`" };
  if (lines.length > 1) return { problem: "the body has more than one Slice line" };
  const match = /^Slice: (\S+)[ \t]*$/.exec(lines[0]);
  if (!match || !validId(match[1])) return { problem: "the Slice line is not `Slice: <id>` with a valid slice id" };
  return { id: match[1] };
}

/// A head's place in the order of `## Heads`: first, round-<n>, round-<n> decisions, final; null
/// for any other name.
export function headRank(name) {
  if (name === "first") return 0;
  if (name === "final") return Infinity;
  const round = /^round-([1-9])( decisions)?$/.exec(name);
  return round ? Number(round[1]) + (round[2] ? 0.5 : 0) : null;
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
  const text = line.trim();
  const parts = text.split(/(?<!\\)\|/);
  return parts.slice(1, text.endsWith("|") ? -1 : undefined).map((cell) => cell.trim());
}

/// A `## ` heading's title, or null; linear, with no backtracking over spaces.
function headingOf(line) {
  let level = 0;
  while (level < line.length && line[level] === "#") level += 1;
  if (level === 0 || level > 6 || (line[level] !== " " && line[level] !== "\t")) return null;
  return { level, title: line.slice(level).trim() };
}

/// Each known `## ` section's first table (header, then body), and the sections found twice.
function readSections(lines) {
  const found = new Map();
  const twice = [];
  let current = null;
  for (const line of lines) {
    const heading = headingOf(line);
    if (heading) {
      current = heading.level === 2 && sections.includes(heading.title) ? heading.title : null;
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
function tableOf(section, name, columns) {
  if (!section || section.rows.length < 2 || !section.rows[1].every((cell) => /^:?-+:?$/.test(cell))) return { problem: `${name}: no table` };
  const [header, , ...body] = section.rows;
  if (header.join("|") !== columns.join("|")) return { problem: `${name}: the columns are not ${columns.join(", ")}` };
  if (body.length === 0) return { problem: `${name}: no rows` };
  return { body };
}

/// One slice file: { data, problems }. `fileName` is the name inside docs/method/slices/.
export function parseSlice(fileName, raw) {
  const problems = [];
  const id = fileName.endsWith(".md") ? fileName.slice(0, -3) : null;
  const goodId = validId(id);
  if (!goodId) problems.push("a file name that is not a slice id");
  if (Buffer.byteLength(raw, "utf8") > maxBytes) return { data: null, problems: [...problems, "the file is larger than 64 KiB"] };
  const lines = raw.replace(/\r\n?/g, "\n").split("\n");
  const end = lines[0] === "---" ? lines.indexOf("---", 1) : -1;
  if (end < 0) return { data: null, problems: [...problems, "no front matter"] };

  const front = new Map();
  for (const line of lines.slice(1, end)) {
    if (line.trim() === "") continue;
    const colon = line.indexOf(":");
    const key = colon > 0 ? line.slice(0, colon) : "";
    if (!/^[A-Za-z0-9_]+$/.test(key)) problems.push("a front-matter line that is not key: value");
    else if (!keys.includes(key)) problems.push("an unknown key");
    else if (front.has(key)) problems.push(`a repeated key: ${key}`);
    else front.set(key, line.slice(colon + 1).trim());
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
  else if (front.has("kind") && goodId && kindOfId(id) !== kind) problems.push("kind does not match the slice id");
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
    if (kind === "docs") problems.push("factor: a docs slice has n/a");
    else if (/^\d{1,2}\.\d\d$/.test(factor) && Number(factor) > 0) data.factor = Number(factor);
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
    const { body, problem } = tableOf(found.get("Heads"), "Heads", headColumns);
    if (problem) problems.push(problem);
    else {
      data.heads = [];
      let lastRank = -1;
      for (const row of body) {
        if (row.length !== 4) {
          problems.push("Heads: a row does not have four cells");
          continue;
        }
        const [head, net, added, removed] = row;
        const rank = headRank(head);
        if (rank === null) problems.push("Heads: a head name is not first, round-<n>, round-<n> decisions or final");
        else if (rank <= lastRank) problems.push("Heads: the heads are not in order");
        else lastRank = rank;
        if (!/^-?\d{1,6}$/.test(net) || !/^\d{1,6}$/.test(added) || !/^\d{1,6}$/.test(removed)) {
          problems.push("Heads: a number is not a whole number");
          continue;
        }
        const parsed = { head, net: Number(net), added: Number(added), removed: Number(removed) };
        if (parsed.net !== parsed.added - parsed.removed) problems.push("Heads: Net is not Added − Removed");
        if (kind === "product" && data.measure === "net" && parsed.net <= 0) problems.push("Heads: Net is not above 0 (measure: net)");
        data.heads.push(parsed);
      }
    }
  }

  if (found.has("Review")) {
    const { body, problem } = tableOf(found.get("Review"), "Review", reviewColumns);
    if (problem) problems.push(problem);
    else {
      data.review = [];
      body.forEach((row, index) => {
        if (row.length !== 6) {
          problems.push("Review: a row does not have six cells");
          return;
        }
        const [round, mode, ...counts] = row;
        if (round !== String(index + 1) || index >= 3) problems.push("Review: the rounds are not 1, 2, 3 in order");
        if (!["standard", "deep"].includes(mode)) problems.push("Review: a mode is not standard or deep");
        if (!counts.every((count) => /^\d{1,3}$/.test(count))) {
          problems.push("Review: a count is not a whole number");
          return;
        }
        const [high, medium, low, owner] = counts.map(Number);
        if (owner > high + medium + low) problems.push("Review: Owner is more than High + Medium + Low");
        data.review.push({ round: index + 1, mode, high, medium, low, owner });
      });
    }
  }

  if (!found.has("Method log")) problems.push("Method log: missing");
  else {
    const { body, problem } = tableOf(found.get("Method log"), "Method log", ["Column", "Value"]);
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

/// Why the PR's slice file is not ready for gh-post merge after `rounds` review rounds, or null
/// (PR #86 round 1, owner): one `## Review` row per round, and a `## Heads` row for the head the last
/// round reviewed (`first` for round 1, `round-<n-1>` or its decisions head for round n) or a later
/// one. A docs slice has no heads.
export function mergeProblem(data, rounds) {
  if ((data.review?.length ?? 0) !== rounds) return "The PR's slice file needs one ## Review row for each review round posted.";
  if (data.kind === "docs") return null;
  const reached = Math.max(-1, ...(data.heads ?? []).map((head) => headRank(head.head) ?? -1));
  if (reached < rounds - 1) return "The PR's slice file has no ## Heads row for the last reviewed head or a later one.";
  return null;
}
