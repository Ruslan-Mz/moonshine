#!/usr/bin/env node
// CI's job `method` (P-ML, owner 2026-12-01; .github/workflows/method.yml): a pull request adds
// exactly one slice file, new, the one its body names (`Slice: <id>`), whose branch point is on the
// PR's history, and adds, changes or deletes no other file under docs/method/slices/, except the
// merged files its one `Corrects: <id>[, <id>…]` line names, which it may edit, never delete or
// rename (PR #86 round 1, owner). The diff runs from the merge base, so slice files main gained after
// the branch point are not counted against the PR. The body and the commits come from the event file
// ($GITHUB_EVENT_PATH), never from `env:`; nothing printed holds the body's text or another file's
// name, since the log is public.
//   node scripts/method/check-pr.mjs <event file>
// Tests: node --test scripts/method-check-pr.test.mjs
import { readFileSync, realpathSync } from "node:fs";
import { pathToFileURL } from "node:url";
import { makeGit, parseSlice, sliceFolder, sliceIdOf, validId } from "./slices.mjs";

const sha = /^[0-9a-f]{40}$/;

/// The ids on the body's one Corrects line: { ids } (none without a line) or { problem }.
function correctedIds(body) {
  const lines = (typeof body === "string" ? body : "").replace(/\r/g, "").split("\n").filter((line) => /^\s*corrects\s*:/i.test(line));
  if (lines.length === 0) return { ids: [] };
  if (lines.length > 1) return { problem: "the body has more than one Corrects line" };
  const match = /^Corrects: (\S+(?:, \S+)*)[ \t]*$/.exec(lines[0]);
  const ids = match ? match[1].split(", ") : [];
  if (!match || !ids.every(validId) || new Set(ids).size !== ids.length) return { problem: "the Corrects line is not `Corrects: <id>[, <id>…]` with valid, distinct slice ids" };
  return { ids };
}

/// The problems of a `pull_request` event's PR, as kinds and counts; empty when it passes.
export function checkPullRequest(git, event) {
  const pr = event?.pull_request;
  const base = pr?.base?.sha;
  const head = pr?.head?.sha;
  if (typeof base !== "string" || typeof head !== "string" || !sha.test(base) || !sha.test(head)) return ["the event names no base and head commit"];
  const problems = [];
  const named = sliceIdOf(pr.body);
  if (named.problem) problems.push(named.problem);
  const id = named.id ?? null;
  const corrects = correctedIds(pr.body);
  if (corrects.problem) problems.push(corrects.problem);
  const correctedIdList = corrects.ids ?? [];
  if (id !== null && correctedIdList.includes(id)) problems.push("the Corrects line names the PR's own slice");

  const branchPoint = git(["merge-base", base, head]).trim();
  const corrected = new Set();
  let missing = 0;
  for (const correctedId of correctedIdList) {
    const path = `${sliceFolder}/${correctedId}.md`;
    if (git(["ls-tree", "--full-tree", branchPoint, "--", path]).trim() === "") missing += 1;
    else corrected.add(path);
  }
  if (missing > 0) problems.push(`a Corrects id names no merged slice file (${missing})`);

  const fields = git(["diff-tree", "-r", "-z", "--no-renames", "--name-status", branchPoint, head, "--", `${sliceFolder}/`]).split("\0");
  const own = id === null ? null : `${sliceFolder}/${id}.md`;
  let others = 0;
  let ownStatus = null;
  for (let index = 0; index + 1 < fields.length; index += 2) {
    const [status, path] = [fields[index], fields[index + 1]];
    if (path === own) ownStatus = status;
    else if (corrected.has(path)) {
      if (status !== "M") problems.push("a corrected slice file is deleted or renamed");
      else {
        const name = path.slice(sliceFolder.length + 1);
        for (const problem of parseSlice(name, git(["cat-file", "blob", `${head}:${path}`])).problems) problems.push(`a corrected slice file: ${problem}`);
      }
    } else others += 1;
  }
  if (others > 0) problems.push(`${others} other change${others === 1 ? "" : "s"} under ${sliceFolder}/`);
  if (own !== null) {
    if (ownStatus === null) problems.push("the PR adds no slice file named in its body");
    else if (ownStatus !== "A") problems.push("the PR's slice file is not new");
    else {
      const found = parseSlice(`${id}.md`, git(["cat-file", "blob", `${head}:${own}`]));
      for (const problem of found.problems) problems.push(`the PR's slice file: ${problem}`);
      if (found.problems.length === 0 && !git.ok(["merge-base", "--is-ancestor", found.data.at, head])) {
        problems.push("the PR's slice file: at: not a commit on the PR's history");
      }
    }
  }
  return [...new Set(problems)];
}

function main(argv) {
  if (argv.length !== 1) {
    console.error("usage: node scripts/method/check-pr.mjs <event file>");
    return 2;
  }
  let event;
  try {
    event = JSON.parse(readFileSync(argv[0], "utf8"));
  } catch {
    // A parse error's message can quote the input, which holds the body.
    console.error("method: the event file cannot be read as JSON");
    return 1;
  }
  try {
    const problems = checkPullRequest(makeGit(process.cwd()), event);
    for (const problem of problems) console.error(`method: ${problem}`);
    if (problems.length > 0) return 1;
    console.log("method: the PR adds its own slice file and no other");
    return 0;
  } catch (error) {
    console.error(`method: ${error.message}`);
    return 1;
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(realpathSync(process.argv[1])).href) process.exitCode = main(process.argv.slice(2));
