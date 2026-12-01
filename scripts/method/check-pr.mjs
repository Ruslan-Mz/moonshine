#!/usr/bin/env node
// CI's job `method` (P-ML, owner 2026-12-01; .github/workflows/method.yml): a pull request adds
// exactly one slice file, new, the one its body names (`Slice: <id>`), and adds, changes or deletes
// no other file under docs/method/slices/. The diff runs from the merge base, so slice files main
// gained after the branch point are not counted against the PR. The body and the commits come from
// the event file ($GITHUB_EVENT_PATH), never from `env:`; nothing printed holds the body's text or
// another file's name, since the log is public.
//   node scripts/method/check-pr.mjs <event file>
// Tests: node --test scripts/method-check-pr.test.mjs
import { readFileSync, realpathSync } from "node:fs";
import { pathToFileURL } from "node:url";
import { idPattern, makeGit, parseSlice, sliceFolder } from "./slices.mjs";

const sha = /^[0-9a-f]{40}$/;

/// The problems of a `pull_request` event's PR, as kinds and counts; empty when it passes.
export function checkPullRequest(git, event) {
  const pr = event?.pull_request;
  const base = pr?.base?.sha;
  const head = pr?.head?.sha;
  if (typeof base !== "string" || typeof head !== "string" || !sha.test(base) || !sha.test(head)) return ["the event names no base and head commit"];
  const problems = [];
  // Read as gh-post merge reads `Class:` (scripts/guard/merge.mjs): CR stripped, counted in any case.
  const lines = (typeof pr.body === "string" ? pr.body : "").replace(/\r/g, "").split("\n").filter((line) => /^\s*slice\s*:/i.test(line));
  let id = null;
  if (lines.length === 0) problems.push("the body has no line `Slice: <id>`");
  else if (lines.length > 1) problems.push("the body has more than one Slice line");
  else {
    const match = /^Slice: (\S+)[ \t]*$/.exec(lines[0]);
    if (match && idPattern.test(match[1])) id = match[1];
    else problems.push("the Slice line is not `Slice: <id>` with a valid slice id");
  }

  const branchPoint = git(["merge-base", base, head]).trim();
  const fields = git(["diff-tree", "-r", "-z", "--no-renames", "--name-status", branchPoint, head, "--", `${sliceFolder}/`]).split("\0");
  const own = id === null ? null : `${sliceFolder}/${id}.md`;
  let others = 0;
  let ownStatus = null;
  for (let index = 0; index + 1 < fields.length; index += 2) {
    if (fields[index + 1] === own) ownStatus = fields[index];
    else others += 1;
  }
  if (others > 0) problems.push(`${others} other change${others === 1 ? "" : "s"} under ${sliceFolder}/`);
  if (own !== null) {
    if (ownStatus === null) problems.push("the PR adds no slice file named in its body");
    else if (ownStatus !== "A") problems.push("the PR's slice file is not new");
    else {
      for (const problem of parseSlice(`${id}.md`, git(["cat-file", "blob", `${head}:${own}`])).problems) problems.push(`the PR's slice file: ${problem}`);
    }
  }
  return problems;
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
