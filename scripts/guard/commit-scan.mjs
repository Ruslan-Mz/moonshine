// One commit's scan, shared by the pre-push hook (pre-push.mjs), the CI guard
// (scripts/ci/guard-scan.mjs) and gh-post merge (merge.mjs), so all look at a commit the same way:
// its message lines, the names of the files it changes, binary or non-UTF-8 files not on the
// allowlist, and its added lines. A file on the reviewed allowlist is not read at all: only its name
// is scanned. A PNG under docs/assets/ needs no allowlist line when it passes pngProblem() (P-PNG);
// then, too, only its name is scanned. A finding names the commit and the file and line, never the
// matched text. The caller passes its own `git(args, options)`, which returns stdout and must not
// return on a failure.
import { readFileSync } from "node:fs";
import { match, printable, unreadable } from "./matcher.mjs";

const zero = /^0+$/;
const diffOptions = ["--no-commit-id", "--root", "--first-parent", "-m", "--no-renames"];

/// The paths a binary-allowlist.txt names, one per line; `#` starts a comment line. `stop` is
/// called with a message (no path) and must not return.
export function binaryAllowlist(path, stop) {
  let text;
  try {
    text = readFileSync(path, "utf8");
  } catch {
    stop("No readable binary-allowlist.txt.");
  }
  return new Set(text.split(/\r?\n/).filter((line) => line !== "" && !line.startsWith("#")));
}

/// What a commit changes (against its first parent): each path exactly as stored, its new mode, and
/// the new blob, or null for a deletion or a submodule.
function changes(git, sha) {
  const fields = git(["diff-tree", ...diffOptions, "-r", "--raw", "-z", sha]).split("\0");
  const result = [];
  for (let index = 0; index + 1 < fields.length; index += 2) {
    // ":<old mode> <new mode> <old blob> <new blob> <status>", then the path
    const [, mode, , blob] = fields[index].slice(1).split(" ");
    const kept = !zero.test(blob) && mode !== "160000";
    result.push({ path: fields[index + 1], mode, blob: kept ? blob : null });
  }
  return result;
}

// P-PNG (docs/specs/phase-1-see.md, DOCS-README-2; owner, 2026-12-19): a PNG under docs/assets/
// passes without an allowlist line iff it is a regular file of at most 2 MB, a well-formed PNG, and
// its chunks are only image and sRGB colour chunks. Its bytes are not scanned further, as an
// allowlisted file's are not: a crafted file can still carry raw bytes in stored deflate blocks or
// PLTE, which the guard does not claim to stop; pixels that show text stay the PR's hand check.
const assetFolder = /^docs\/assets\//;
const assetPng = /^docs\/assets\/.+\.png$/;
const pngLimit = 2 * 1024 * 1024;
const pngSignature = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
// The colour chunks allowed, each with its length.
const colourChunks = { sRGB: 1, gAMA: 4, cHRM: 32 };
// Registered names a reason may print; any other type, being bytes from the file, is not printed.
const registered = new Set(
  "IHDR PLTE IDAT IEND sRGB gAMA cHRM iCCP cICP mDCV cLLI sBIT tRNS bKGD hIST pHYs sPLT eXIf tIME tEXt zTXt iTXt acTL fcTL fdAT caBX iDOT".split(" "),
);
// The bit depths each colour type allows.
const depths = { 0: [1, 2, 4, 8, 16], 2: [8, 16], 3: [1, 2, 4, 8], 4: [8, 16], 6: [8, 16] };
const crcTable = Array.from({ length: 256 }, (_, n) => {
  let c = n;
  for (let k = 0; k < 8; k += 1) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c >>> 0;
});

function crc32(bytes) {
  let c = 0xffffffff;
  for (const byte of bytes) c = crcTable[(c ^ byte) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function validHeader(data) {
  if (data.length !== 13) return false;
  const inRange = (n) => n >= 1 && n <= 0x7fffffff;
  const [depth, colour, compression, filter, interlace] = data.subarray(8);
  return (
    inRange(data.readUInt32BE(0)) &&
    inRange(data.readUInt32BE(4)) &&
    (depths[colour]?.includes(depth) ?? false) &&
    compression === 0 &&
    filter === 0 &&
    interlace <= 1
  );
}

/// Why `bytes`, stored with git mode `mode`, is not an accepted PNG, or null. A reason names a chunk
/// type only when it is a registered name, never other bytes of the file.
export function pngProblem(bytes, mode) {
  if (mode !== "100644") return "not a regular file";
  if (bytes.length > pngLimit) return "larger than 2 MB";
  if (bytes.length < 8 || !bytes.subarray(0, 8).equals(pngSignature)) return "not a PNG";
  let colour = null; // from IHDR
  let depth = 0; // from IHDR
  let palette = false; // a PLTE seen
  let image = false; // an IDAT seen
  let end = false; // IEND seen
  const seen = new Set();
  for (let at = 8; at < bytes.length; ) {
    if (end) return "data after IEND";
    if (at + 12 > bytes.length) return "a truncated chunk";
    const length = bytes.readUInt32BE(at);
    if (length > bytes.length - at - 12) return "a truncated chunk";
    const typeBytes = bytes.subarray(at + 4, at + 8);
    if (!typeBytes.every((byte) => (byte >= 0x41 && byte <= 0x5a) || (byte >= 0x61 && byte <= 0x7a))) {
      return "a malformed chunk type";
    }
    const type = typeBytes.toString("latin1");
    const data = bytes.subarray(at + 8, at + 8 + length);
    if (crc32(bytes.subarray(at + 4, at + 8 + length)) !== bytes.readUInt32BE(at + 8 + length)) {
      return "a chunk with a bad CRC";
    }
    at += 12 + length;
    if (colour === null && type !== "IHDR") return "IHDR is not first";
    if (type === "IHDR") {
      if (colour !== null) return "a second IHDR";
      if (!validHeader(data)) return "a bad IHDR chunk";
      [depth, colour] = data.subarray(8, 10);
    } else if (Object.hasOwn(colourChunks, type)) {
      if (seen.has(type)) return `a second ${type}`;
      if (palette || image) return `${type} after PLTE or IDAT`;
      if (length !== colourChunks[type] || (type === "sRGB" && data[0] > 3)) return `a bad ${type} chunk`;
    } else if (type === "PLTE") {
      if (palette) return "a second PLTE";
      if (image) return "PLTE after IDAT";
      if (colour === 0 || colour === 4) return "a PLTE in a grey image";
      // 1 to 256 entries, and in a palette image no more than its bit depth can index.
      const entries = length / 3;
      if (length === 0 || length > 768 || length % 3 !== 0 || (colour === 3 && entries > 2 ** depth)) {
        return "a bad PLTE chunk";
      }
      palette = true;
    } else if (type === "IDAT") {
      image = true;
    } else if (type === "IEND") {
      if (length !== 0) return "a bad IEND chunk";
      end = true;
    } else {
      return registered.has(type) ? `a ${type} chunk` : "an unregistered chunk";
    }
    seen.add(type);
  }
  if (colour === null) return "IHDR is not first";
  if (!image) return "no IDAT";
  if (!end) return "no IEND";
  if (colour === 3 && !palette) return "a palette image without PLTE";
  return null;
}

/// Added lines of one file in one commit, with their line numbers in that commit.
function* addedLines(git, sha, path) {
  const diff = git([
    "diff-tree", ...diffOptions, "-p", "--unified=0", "--no-color", "--no-ext-diff", "--no-textconv", "--text", sha,
    "--", `:(literal)${path}`,
  ]);
  let line = 0;
  let inHunk = false;
  for (const text of diff.split("\n")) {
    if (text.startsWith("@@ ")) {
      inHunk = true;
      line = Number(/\+(\d+)/.exec(text.slice(3))?.[1] ?? 0);
    } else if (inHunk && text.startsWith("+")) {
      yield { line, text: text.slice(1) };
      line += 1;
    }
  }
}

/// Appends one line per match in commit `sha` to `findings`.
export function scan(git, sha, entries, allowed, findings) {
  const short = sha.slice(0, 9);
  git(["log", "-1", "--format=%B", sha])
    .split("\n")
    .forEach((text, index) => {
      const kind = match(text, entries);
      if (kind) findings.push(`commit ${short}, message line ${index + 1}: ${kind}`);
    });
  for (const { path, mode, blob } of changes(git, sha)) {
    const kind = match(path, entries);
    if (kind) findings.push(`commit ${short}, a file name: ${kind}`);
    if (allowed.has(path)) continue;
    const where = printable(path, entries);
    if (blob !== null) {
      const bytes = git(["cat-file", "blob", blob], { encoding: "buffer" });
      if (assetPng.test(path)) {
        // Accepted or refused, the file's bytes and added lines are not scanned further.
        const why = pngProblem(bytes, mode);
        if (why) findings.push(`commit ${short}, ${where}: not an accepted PNG: ${why}`);
        continue;
      }
      const why = unreadable(bytes);
      const hint = assetFolder.test(path) ? " (under docs/assets/ only a checked .png file passes)" : "";
      if (why) findings.push(`commit ${short}, ${where}: ${why}${hint}`);
    }
    for (const added of addedLines(git, sha, path)) {
      const kind = match(added.text, entries);
      if (kind) findings.push(`commit ${short}, ${where}:${added.line}: ${kind}`);
    }
  }
}
