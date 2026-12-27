// Tests for check-ai-vendors.mjs on throwaway folders: node --test scripts/check-ai-vendors.test.mjs
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

const script = join(dirname(fileURLToPath(import.meta.url)), "check-ai-vendors.mjs");
const repository = dirname(dirname(fileURLToPath(import.meta.url)));
const source = "MoonShineCore/Sources/MoonShineCore/A.swift";

function run(root) {
  return spawnSync("node", [script, root], { encoding: "utf8" });
}

/// A throwaway repository with `MoonShineCore` and the given files.
function repositoryWith(files, folders = ["MoonShineCore"]) {
  const root = mkdtempSync(join(tmpdir(), "ai-vendors-"));
  for (const folder of folders) mkdirSync(join(root, folder), { recursive: true });
  for (const [path, text] of Object.entries(files)) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), text);
  }
  return root;
}

function check(files, folders) {
  return run(repositoryWith(files, folders));
}

const escape = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

/// `text` after a first line `import Foundation`; the finding is on line 2.
function fails(text, word, where = source) {
  const result = check({ [where]: `import Foundation\n${text}\n` });
  assert.equal(result.status, 1, `${text}\n${result.stdout}${result.stderr}`);
  assert.match(result.stdout, new RegExp(`^${escape(where)}:2: ${escape(word)}$`, "m"), text);
}

function passes(text, where = source) {
  const result = check({ [where]: `import Foundation\n${text}\n` });
  assert.equal(result.status, 0, `${text}\n${result.stdout}${result.stderr}`);
  assert.match(result.stdout, /clean/);
}

const words = [
  "anthropic", "claude", "openai", "gemini", "gemma", "ollama", "mistral", "llama", "qwen", "deepseek",
  "opus", "sonnet", "haiku", "fable", "mythos",
];

test("each word fails in a comment and in a string, in any case", () => {
  for (const word of words) {
    const capital = word[0].toUpperCase() + word.slice(1);
    fails(`// Asks ${capital} for a summary.`, word);
    fails(`let name = "${word}"`, word);
    fails(`let name = "${word.toUpperCase()}-1"`, word);
  }
});

test("names joined in code are split into words", () => {
  fails("struct ClaudeProvider {}", "claude");
  fails("let openAIKey = key", "open ai");
  fails("let LMStudioHost = host", "lm studio");
  fails('let tool = "lm-studio"', "lm studio");
  fails("let deep_seek = 1", "deep seek");
  fails("let anthropicClient2 = client", "anthropic");
  fails("let model = sonnet4", "sonnet");
  fails('let model = "gpt-4o"', "gpt");
  fails('let model = "gpt4o-mini"', "gpt");
  fails("let GPT5 = model", "gpt");
  fails('let model = "gpt-oss-120b"', "gpt");
  fails("struct ChatGPTClient {}", "gpt");
  fails('let base = "https://generativelanguage.google.com"', "google");
  fails("struct GrokReply {}", "grok");
  fails("let cohereKey = key", "cohere");
  fails("let xAIModel = model", "x ai");
  fails('let vendor = "XAI"', "xai");
  fails("let xai_base = url", "xai");
});

test("the two instruction file names pass; other words with the same letters pass", () => {
  for (const text of [
    "// CLAUDE.md rule 5: no raw values.",
    "/// See CLAUDE.local.md, then CLAUDE.md.",
    'let note = "(CLAUDE.md, rule 8)"',
    "let octopus = 1",
    "let affable = true",
    "let claudette = name",
    "let preclaude = name",
    "let opened = isOpen; let aid = 2",
    "let gpTotal = 3",
  ]) {
    passes(text);
  }
});

test("CLAUDE alone, claude.md and a longer name fail", () => {
  fails("// See CLAUDE for this.", "claude");
  fails("// See claude.md for this.", "claude");
  fails("// See Claude.md for this.", "claude");
  fails("// See CLAUDE.mdx for this.", "claude");
  fails("// See FooCLAUDE.md for this.", "claude");
  fails("// See CLAUDE.local.mdx for this.", "claude");
});

test("every file under MoonShineCore is searched, whatever its extension; build folders are not", () => {
  for (const where of [
    "MoonShineCore/Package.swift",
    "MoonShineCore/Tests/MoonShineCoreTests/A.swift",
    "MoonShineCore/Sources/MoonShineCore/notes.md",
    "MoonShineCore/Sources/MoonShineCore/Resources/model.json",
    "MoonShineCore/README",
  ]) {
    fails("// Ollama", "ollama", where);
  }
  const result = check({
    "MoonShineCore/.build/checkouts/B.swift": "// Ollama\n",
    "MoonShineCore/Sources/.build/B.swift": "// Ollama\n",
    "Adapters/Sources/AIAdapter/Client.swift": "// Ollama, Claude, gpt-4o\n",
  });
  assert.equal(result.status, 0, result.stdout + result.stderr);
  assert.match(result.stdout, /clean/);
});

test("a symbolic link under MoonShineCore is a finding", () => {
  const root = repositoryWith({ "Elsewhere/B.swift": "let x = 1\n" });
  const link = "MoonShineCore/Sources/B.swift";
  mkdirSync(dirname(join(root, link)), { recursive: true });
  symlinkSync(join(root, "Elsewhere/B.swift"), join(root, link));
  const result = run(root);
  assert.equal(result.status, 1, result.stdout + result.stderr);
  assert.match(result.stdout, new RegExp(`^${escape(link)}: symbolic link$`, "m"));
});

test("a missing MoonShineCore exits 2", () => {
  const result = check({}, []);
  assert.equal(result.status, 2, result.stdout + result.stderr);
  assert.match(result.stderr, /not a folder/);
  assert.equal(check({}).status, 0);
});

test("a finding prints the list's word, never the line", () => {
  const result = check({ [source]: "let zebraSecret = ClaudeProvider(key: walrusSecret)\n" });
  assert.equal(result.status, 1, result.stdout + result.stderr);
  assert.match(result.stdout, /A\.swift:1: claude$/m);
  for (const secret of ["zebra", "walrus", "Provider", "Claude"]) {
    assert.doesNotMatch(result.stdout + result.stderr, new RegExp(secret), secret);
  }
});

test("the real MoonShineCore is clean", () => {
  const result = run(repository);
  assert.equal(result.status, 0, result.stdout + result.stderr);
});
