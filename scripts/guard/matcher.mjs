// What the push and post guard looks for (CLAUDE.md rule 5): a line of the owner's deny-list, or a
// path inside the vault; and text it cannot scan (binary data, invalid UTF-8). Shared by
// pre-push.mjs, commit-scan.mjs and gh-post.mjs, and by the guard in CI (scripts/ci/guard-scan.mjs);
// scripts/install-guard.sh copies the guard folder outside the checkout, with a config.json naming
// the deny-list and the scratchpad roots. A result is a kind, never the matched text: guard output
// reaches the terminal, session logs and the public CI log.
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { dirname, isAbsolute, join } from "node:path";
import { fileURLToPath } from "node:url";

// A path into the vault folder, an absolute path to it, or an Obsidian link that names a note. The
// default location alone, as the docs write it (`~/` + the folder), and link templates with `…`
// (folded to `...`) pass. `[/]`, not `\/`: an escaped slash counts as `/`, so `\/` would make this
// file match itself. The patterns run on folded text.
const vaultPaths = [
  /obsidianv[/]\S/,
  /[/]users[/][^/\s]+[/]obsidianv(?!\w)/,
  /obsidian:[/][/]\S*?[?&](?:amp;)?(?:file|path|filepath)=(?!\.\.\.)[^&\s`'"]/,
  /obsidian:[/][/]vault[/][^/\s]+[/]\S/,
];

const invisible = /[\p{Default_Ignorable_Code_Point}\p{Cf}]/gu;

/// Entries and text alike: no invisible characters, NFKC, lower case, one kind of space, е for ё.
/// Invisible characters go before NFKC, so one between a letter and its combining mark does not
/// stop the composition, and again after it, in case NFKC produces one (no code point outside the
/// class maps into it in Node's current Unicode tables; the second pass covers later tables).
export function fold(text) {
  return text
    .replace(invisible, "")
    .normalize("NFKC")
    .replace(invisible, "")
    .toLowerCase()
    .replace(/\p{White_Space}+/gu, " ")
    .replace(/ё/g, "е");
}

/// Escaped spellings of `/` (JSON `\/`, URL `%2F`) count as `/` for the vault check.
function unescapeSlashes(text) {
  return text.replace(/\\\//g, "/").replace(/%2f/gi, "/");
}

/// The 12-digit name of the `s/<id>` scratchpad folder Claude Code gives the session `session`, or
/// null when `session` is not a lower-case UUID (P-SP2): the first 8 bytes of SHA-256(session),
/// unsigned big-endian, mod 10^12. Undocumented, found by probe; if Claude Code changes it, no `s/`
/// file is accepted. The hook computes the same (.claude/hooks/read-boundary.py).
export function scratchId(session) {
  if (typeof session !== "string" || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(session)) return null;
  return (createHash("sha256").update(session).digest().readBigUInt64BE(0) % 10n ** 12n).toString().padStart(12, "0");
}

/// The installed config.json next to this file: { denyList, scratchRoots, scratchBase?, mainGitDir,
/// claude? }. A config without scratchBase (installed before P-SP2) is accepted; gh-post then
/// accepts no `s/` scratchpad.
/// `stop` is called with a message (no path) and must not return.
export function config(stop) {
  let value;
  try {
    value = JSON.parse(readFileSync(join(dirname(fileURLToPath(import.meta.url)), "config.json"), "utf8"));
  } catch {
    stop("No readable config.json next to the guard; reinstall the guard (CLAUDE.md → Commands → Guard).");
  }
  const absolute = (path) => typeof path === "string" && isAbsolute(path);
  if (!absolute(value?.denyList)) stop("config.json names no absolute deny-list path; reinstall the guard (CLAUDE.md → Commands → Guard).");
  const roots = value.scratchRoots;
  if (!Array.isArray(roots) || roots.length === 0 || !roots.every(absolute)) {
    stop("config.json names no absolute scratchpad roots; reinstall the guard (CLAUDE.md → Commands → Guard).");
  }
  if ("scratchBase" in value && !absolute(value.scratchBase)) {
    stop("config.json names no absolute scratchpad base; reinstall the guard (CLAUDE.md → Commands → Guard).");
  }
  if (!absolute(value.mainGitDir)) stop("config.json names no main git folder; reinstall the guard (CLAUDE.md → Commands → Guard).");
  return value;
}

/// The deny-list entries, folded. A line holding a control character or U+FFFD (what an invalid
/// byte reads as) stops, with its line number only.
export function parseDenyList(text, stop) {
  const entries = [];
  text.split(/\r\n|[\n\r\u2028\u2029]/).forEach((line, index) => {
    if (/[\p{Cc}\uFFFD]/u.test(line)) {
      stop(`The deny-list has a control character or an invalid byte on line ${index + 1}.`);
    }
    const entry = fold(line).trim();
    if (entry !== "") entries.push(entry);
  });
  if (entries.length === 0) stop("The deny-list has no entries.");
  return entries;
}

/// The entries of the deny-list named in config.json.
export function denyList(stop) {
  const path = config(stop).denyList;
  let text;
  try {
    text = readFileSync(path, "utf8");
  } catch {
    stop("The deny-list named in config.json cannot be read.");
  }
  return parseDenyList(text, stop);
}

/// What a text matches, as a kind, or null.
export function match(text, entries) {
  const folded = fold(text);
  if (entries.some((entry) => folded.includes(entry))) return "a deny-list entry";
  const plain = unescapeSlashes(folded);
  if (vaultPaths.some((pattern) => pattern.test(plain))) return "a vault path";
  return null;
}

const utf8 = new TextDecoder("utf-8", { fatal: true });

/// Why bytes cannot be scanned as text, or null: a NUL or another C0 control besides tab, line
/// feed, form feed and carriage return (binary data, UTF-16), or bytes that are not UTF-8.
export function unreadable(bytes) {
  if (/[\x00-\x08\x0b\x0e-\x1f]/.test(bytes.toString("latin1"))) return "binary data";
  try {
    utf8.decode(bytes);
  } catch {
    return "invalid UTF-8";
  }
  return null;
}

/// A file name safe to print: quoted (control characters escaped), or a placeholder when the name
/// itself matches.
export function printable(path, entries) {
  return match(path, entries) ? "a file whose name matches" : JSON.stringify(path);
}
