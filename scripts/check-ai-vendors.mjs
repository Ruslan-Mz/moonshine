#!/usr/bin/env node
// Core names no AI vendor or model (ADR-0005; LT3b): the AI port is vendor-neutral, and a vendor
// lives only in its adapter. Searches every file under `MoonShineCore/`, of any extension,
// comments and strings included; only folders named `.build` are skipped.
//
// How a line is read:
// 1. The repository's instruction file names `CLAUDE.md` and `CLAUDE.local.md` are removed
//    first, case-sensitive and as whole names: Core cites the rules by file. `claude.md`,
//    `CLAUDE` alone and `CLAUDE.mdx` still fail.
// 2. The line is split into words: before an upper-case letter that follows a lower-case one,
//    before the last capital of a run followed by a lower-case letter, and at every character
//    that is not a letter (digits included). `ClaudeProvider` gives `claude`, `provider`;
//    `openAIKey` gives `open`, `ai`, `key`; `LMStudio` gives `lm`, `studio`.
// 3. The words are compared in lower case with the single words and the neighbouring pairs
//    below. Whole words only: `octopus`, `affable`, `claudette` and `preclaude` pass.
// 4. Separately, on the line as it is, case-insensitive: `gpt`, an optional `-`, and a digit
//    (`gpt-4o`, `gpt4o-mini`).
//
// It is a text search over the words listed below: it catches a vendor named by accident, not a
// name spelled to hide it (`c-l-a-u-d-e`), nor a vendor or model the list does not name.
// A symbolic link under the folder is a finding: SwiftPM compiles what it points to, and the
// search does not follow it.
//
// Usage: node scripts/check-ai-vendors.mjs [repository root]
// Exit 0 clean, 1 with `file:line: <word>` per finding (the list's word, never the line's
// text), 2 when `MoonShineCore` is missing.
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative, sep } from "node:path";

const folder = "MoonShineCore";

const single = new Set([
  "anthropic", "claude", "openai", "gemini", "gemma", "ollama", "mistral", "llama", "qwen", "deepseek",
  "opus", "sonnet", "haiku", "fable", "mythos",
  // A word of its own: `ChatGPT`, `gpt-oss` (PR #132 round 1). With a digit it is also matched below.
  "gpt",
  // The owner's decision on PR #132 round 1: names that cannot be an ordinary word. Short ones
  // (`phi`, the o-series ids) are left to review; this list is the contract.
  "google", "grok", "cohere", "xai",
]);
const pairs = [
  ["open", "ai"],
  ["lm", "studio"],
  ["deep", "seek"],
  // `xAI` splits into `x` and `ai`.
  ["x", "ai"],
];
const gpt = /gpt-?\d/i;
// The instruction files' names, not inside a longer name.
const instructionFiles = /(?<![\p{L}\p{N}_])CLAUDE(?:\.local)?\.md(?![\p{L}\p{N}_])/gu;
// A run of capitals before a capital that starts a lower-case word (`LM` of `LMStudio`); a word
// with at most one leading capital; a run of capitals; any other run of letters.
const wordPattern = /\p{Lu}+(?=\p{Lu}\p{Ll})|\p{Lu}?\p{Ll}+|\p{Lu}+|\p{L}+/gu;

/// The line's words, in lower case.
function words(line) {
  return (line.replace(instructionFiles, " ").match(wordPattern) ?? []).map((word) => word.toLowerCase());
}

/// Every file under `dir`, and every symbolic link (a finding, never followed).
function walk(dir) {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = join(dir, entry.name);
    if (entry.isSymbolicLink()) return [{ path, link: true }];
    if (entry.isDirectory()) return entry.name === ".build" ? [] : walk(path);
    return entry.isFile() ? [{ path }] : [];
  });
}

const root = process.argv[2] ?? ".";
if (!(existsSync(join(root, folder)) && statSync(join(root, folder)).isDirectory())) {
  console.error(`check-ai-vendors: not a folder: ${folder}`);
  process.exit(2);
}

// A set: one word found twice on one line is one finding.
const findings = new Set();
for (const { path, link } of walk(join(root, folder))) {
  const file = relative(root, path).split(sep).join("/");
  if (link) {
    findings.add(`${file}: symbolic link`);
    continue;
  }
  readFileSync(path, "utf8")
    .split("\n")
    .forEach((line, index) => {
      const at = `${file}:${index + 1}`;
      const found = words(line);
      for (const word of found) if (single.has(word)) findings.add(`${at}: ${word}`);
      for (let i = 0; i + 1 < found.length; i += 1) {
        for (const [first, second] of pairs) {
          if (found[i] === first && found[i + 1] === second) findings.add(`${at}: ${first} ${second}`);
        }
      }
      if (gpt.test(line)) findings.add(`${at}: gpt`);
    });
}

if (findings.size > 0) {
  console.log("An AI vendor or model named in MoonShineCore (ADR-0005):");
  console.log([...findings].join("\n"));
  process.exit(1);
}
console.log("AI vendors in Core: clean");
