// Tests for the pre-push guard on throwaway repositories: node --test scripts/pre-push.test.mjs
// Each test installs the guard with the repository's copy of scripts/install-guard.sh into its own
// temporary HOME (scripts/guard-fixture.mjs). Every deny-list entry here is invented.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { appendFileSync, mkdirSync, readFileSync, realpathSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { deflateSync } from "node:zlib";
import { pngProblem } from "./guard/commit-scan.mjs";
import {
  chunk,
  commit,
  denyListFile,
  idat,
  iend,
  ihdr,
  install,
  installed,
  ok,
  git,
  png,
  pngSignature as signature,
  repository,
  secret,
  storedZlib,
  vault,
} from "./guard-fixture.mjs";

/// A working repository on branch `feature`, with the guard installed and a deny-list.
function setUp({ denyList = `${secret}\n\nкирилл тест\nmirelbrook\n` } = {}) {
  const work = repository();
  ok(work, "switch", "-q", "-c", "feature");
  work.denyList = denyListFile(work, denyList);
  const result = install(work, [work.denyList]);
  assert.equal(result.status, 0, result.stderr);
  return work;
}

function push(work, ...refspecs) {
  return git(work, "push", "origin", ...(refspecs.length ? refspecs : ["feature"]));
}

function passes(result) {
  assert.equal(result.status, 0, result.stderr);
}

function blocked(result, ...expected) {
  assert.notEqual(result.status, 0, result.stderr);
  assert.match(result.stderr, /pre-push: push blocked/);
  for (const text of expected) assert.ok(result.stderr.includes(text), `missing "${text}" in:\n${result.stderr}`);
  const lower = result.stderr.toLowerCase();
  for (const leak of [secret.toLowerCase(), "quolltail", "кирилл", "mirelbrook", "projects/plan"]) {
    assert.ok(!lower.includes(leak), `the matched text must not be printed:\n${result.stderr}`);
  }
}

test("a clean commit pushes", () => {
  const work = setUp();
  commit(work, "docs/a.md", "line one\nline two\n", "clean");
  passes(push(work));
});

test("a deny-list line in an added line blocks with file and line, not the text", () => {
  const work = setUp();
  commit(work, "docs/a.md", `one\ntwo\nnote by ${secret.toUpperCase()} here\n`, "add note");
  blocked(push(work), '"docs/a.md":3', "a deny-list entry");
});

test("matching ignores case beyond ASCII", () => {
  const work = setUp();
  commit(work, "a.txt", "x КИРИЛЛ ТЕСТ y\n", "cyrillic");
  blocked(push(work), '"a.txt":1');
});

test("a line added in one commit and removed in the next still blocks", () => {
  const work = setUp();
  commit(work, "a.md", `${secret}\n`, "add");
  commit(work, "a.md", "clean\n", "remove");
  blocked(push(work), '"a.md":1');
});

test("a commit message line blocks", () => {
  const work = setUp();
  commit(work, "a.md", "clean\n", `subject\n\nbody mentions ${secret}`);
  blocked(push(work), "message line 3");
});

test("a matching file name is reported without the name", () => {
  const work = setUp();
  commit(work, `notes/${secret}.md`, "clean\n", "file");
  blocked(push(work), "a file name: a deny-list entry");
});

test("a matching name with a space and matching content prints neither", () => {
  const work = setUp();
  commit(work, `notes/${secret} draft.md`, `about ${secret}\n`, "file");
  blocked(push(work), "a file name: a deny-list entry", "a file whose name matches:1");
});

test("a matching name with a quote is flagged as a file name", () => {
  const work = setUp();
  commit(work, `notes/"${secret}".md`, `about ${secret}\n`, "file");
  blocked(push(work), "a file name: a deny-list entry", "a file whose name matches:1");
});

test("a clean name with a space and a quote is printed quoted", () => {
  const work = setUp();
  commit(work, 'notes/my "plan" a.md', `about ${secret}\n`, "file");
  blocked(push(work), '"notes/my \\"plan\\" a.md":1');
});

for (const [name, line] of [
  ["inside the vault", `see ~/${vault}/Projects/Plan.md`],
  ["an absolute vault path", `root /Users/someone/${vault} here`],
  ["a lower-case vault path", `see ~/${vault.toLowerCase()}/Projects/Plan.md`],
  ["a JSON-escaped vault path", `"\\/Users\\/someone\\/${vault}\\/Projects\\/Plan.md"`],
  ["a URL-encoded vault path", `~%2F${vault}%2FProjects%2FPlan.md`],
  ["an Obsidian link to a note", "obsidian" + "://open?vault=" + vault + "&file=" + "Projects%2FPlan"],
]) {
  test(`${name} blocks`, () => {
    const work = setUp();
    commit(work, "a.md", `${line}\n`, "path");
    blocked(push(work), '"a.md":1', "a vault path");
  });
}

test("the vault's default location and link templates pass", () => {
  const work = setUp();
  commit(
    work,
    "a.md",
    `the vault (\`~/${vault}\`) and ${vault}Vault types\nuses \`obsidian://open?vault=…&file=…\` and \`obsidian://open\`\n`,
    "default",
  );
  passes(push(work));
});

test("a root commit is scanned", () => {
  const work = setUp();
  ok(work, "switch", "-q", "--orphan", "fresh");
  commit(work, "a.md", `${secret}\n`, "root");
  blocked(push(work, "fresh"), '"a.md":1');
});

test("a line added by a merge commit is scanned", () => {
  const work = setUp();
  ok(work, "switch", "-q", "-c", "side");
  commit(work, "b.md", "side\n", "side");
  ok(work, "switch", "-q", "feature");
  commit(work, "c.md", "feature\n", "feature");
  ok(work, "merge", "-q", "--no-ff", "--no-commit", "side");
  writeFileSync(join(work.cwd, "d.md"), `${secret}\n`);
  ok(work, "add", "d.md");
  ok(work, "commit", "-q", "-m", "merge");
  blocked(push(work), '"d.md":1');
});

test("commits already on the remote are not scanned again", () => {
  const work = setUp();
  commit(work, "a.md", `${secret}\n`, "old");
  ok(work, "push", "-q", "--no-verify", "origin", "feature");
  ok(work, "fetch", "-q", "origin");
  commit(work, "b.md", "clean\n", "new");
  passes(push(work));
});

test("a new branch cut from a matching commit already on the remote pushes", () => {
  const work = setUp();
  ok(work, "switch", "-q", "main");
  commit(work, "a.md", `${secret}\n`, "old");
  ok(work, "push", "-q", "--no-verify", "origin", "main");
  ok(work, "fetch", "-q", "origin");
  ok(work, "switch", "-q", "-c", "fresh");
  commit(work, "b.md", "clean\n", "new");
  passes(push(work, "fresh"));
});

test("a matching branch name blocks without printing it", () => {
  const work = setUp();
  commit(work, "a.md", "clean\n", "clean");
  blocked(push(work, "HEAD:refs/heads/feat/mirelbrook-notes"), "the remote ref name: a deny-list entry");
});

test("a push to main is blocked", () => {
  const work = setUp();
  commit(work, "a.md", "clean\n", "clean");
  blocked(push(work, "feature:main"), "main changes through a merged pull request");
});

test("a push of two refs is blocked", () => {
  const work = setUp();
  commit(work, "a.md", "clean\n", "clean");
  blocked(push(work, "HEAD:refs/heads/x", "+HEAD:refs/heads/other"), "updates 2 refs");
});

test("a tag is blocked", () => {
  const work = setUp();
  commit(work, "a.md", "clean\n", "clean");
  ok(work, "tag", "-a", "v1", "-m", "a tag");
  blocked(push(work, "refs/tags/v1"), "Only branches");
});

for (const refspec of [":feature", "+:refs/heads/feature"]) {
  test(`a deletion (${refspec}) is blocked`, () => {
    const work = setUp();
    commit(work, "a.md", "clean\n", "clean");
    passes(push(work));
    blocked(push(work, refspec), "Deleting a remote ref");
  });
}

test("a force push of the branch HEAD is on is allowed", () => {
  const work = setUp();
  commit(work, "a.md", "one\n", "one");
  passes(push(work));
  ok(work, "commit", "-q", "--amend", "-m", "rewritten");
  passes(push(work, "+feature"));
});

test("a non-fast-forward update of another branch is blocked", () => {
  const work = setUp();
  commit(work, "a.md", "one\n", "one");
  passes(push(work, "HEAD:refs/heads/victim"));
  ok(work, "fetch", "-q", "origin");
  ok(work, "commit", "-q", "--amend", "-m", "rewritten");
  blocked(push(work, "+HEAD:refs/heads/victim"), "non-fast-forward");
});

test("a fast-forward update of another branch is allowed", () => {
  const work = setUp();
  commit(work, "a.md", "one\n", "one");
  passes(push(work, "HEAD:refs/heads/other"));
  commit(work, "b.md", "two\n", "two");
  passes(push(work, "HEAD:refs/heads/other"));
});

for (const file of ["matcher.mjs", "commit-scan.mjs", "pre-push.mjs", "gh-post.mjs", "binary-allowlist.txt"]) {
  test(`an installed ${file} that differs from the checkout's warns but does not block`, () => {
    const work = setUp();
    commit(work, "a.md", "clean\n", "clean");
    const same = push(work);
    passes(same);
    assert.doesNotMatch(same.stderr, /differs/);

    appendFileSync(installed(work, "guard", file), "\n// changed\n");
    commit(work, "b.md", "clean\n", "clean");
    const stale = push(work);
    passes(stale);
    assert.match(stale.stderr, /installed guard differs .* after the change is merged .*installs main's guard/);
  });
}

test("a config.json without the deny-list path blocks", () => {
  const work = setUp();
  const config = installed(work, "guard", "config.json");
  const value = JSON.parse(readFileSync(config, "utf8"));
  delete value.denyList;
  writeFileSync(config, JSON.stringify(value));
  commit(work, "a.md", "clean\n", "clean");
  blocked(push(work), "config.json names no absolute deny-list path");
});

test("a missing deny-list file blocks", () => {
  const work = setUp();
  rmSync(work.denyList);
  commit(work, "a.md", "clean\n", "clean");
  blocked(push(work), "cannot be read");
});

test("an empty deny-list blocks", () => {
  const work = setUp();
  writeFileSync(work.denyList, "\n  \n");
  commit(work, "a.md", "clean\n", "clean");
  blocked(push(work), "has no entries");
});

test("a folded spelling (a no-break space) blocks", () => {
  const work = setUp();
  commit(work, "a.md", "by Zephyrine\u00A0Quolltail\n", "nbsp");
  blocked(push(work), '"a.md":1', "a deny-list entry");
});

// A1: binary and non-UTF-8 files

for (const [name, content, kind] of [
  ["a UTF-16LE file holding an entry", Buffer.from(`\uFEFF${secret}\n`, "utf16le"), "binary data"],
  ["a UTF-16LE file without a BOM and without ASCII", Buffer.from("кирилл", "utf16le"), "binary data"],
  ["a Latin-1 file", Buffer.from("caf\u00e9 au lait\n", "latin1"), "invalid UTF-8"],
  ["an image", Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 13]), "binary data"],
]) {
  test(`${name} blocks`, () => {
    const work = setUp();
    commit(work, "a.bin", content, "binary");
    blocked(push(work), `"a.bin": ${kind}`);
  });
}

test("tab, form feed and CRLF pass the binary check", () => {
  const work = setUp();
  commit(work, "a.txt", "one\ttwo\r\nthree\fpage\r\n", "text");
  passes(push(work));
});

for (const [name, content] of [
  ["a vertical tab", "one\u000btwo\n"],
  ["an escape", "one\u001b[1mtwo\n"],
]) {
  test(`${name} counts as binary data`, () => {
    const work = setUp();
    commit(work, "a.txt", content, "control");
    blocked(push(work), '"a.txt": binary data');
  });
}

test("a binary file on the installed allowlist passes", () => {
  const work = setUp();
  appendFileSync(installed(work, "guard", "binary-allowlist.txt"), "assets/a.bin\n");
  commit(work, "assets/a.bin", Buffer.from([0x89, 0x50, 0x4e, 0x47, 0, 0]), "binary");
  passes(push(work));
});

test("a file on the installed allowlist is never read, but its name is still scanned", () => {
  const work = setUp();
  appendFileSync(installed(work, "guard", "binary-allowlist.txt"), `assets/a.bin\nassets/${secret}.bin\n`);
  commit(work, "assets/a.bin", Buffer.from(`\u0000 ${secret}\n`), "binary with text");
  passes(push(work));
  commit(work, `assets/${secret}.bin`, Buffer.from([0, 1, 2]), "binary");
  blocked(push(work), "a file name: a deny-list entry");
});

test("a binary file whose name matches prints the placeholder", () => {
  const work = setUp();
  commit(work, `notes/${secret}.bin`, Buffer.from([0, 1, 2]), "binary");
  blocked(push(work), "a file name: a deny-list entry", "a file whose name matches: binary data");
});

test("deleting a binary file already on the remote passes", () => {
  const work = setUp();
  commit(work, "a.bin", Buffer.from([0, 1, 2]), "binary");
  ok(work, "push", "-q", "--no-verify", "origin", "feature");
  ok(work, "rm", "-q", "a.bin");
  ok(work, "commit", "-q", "-m", "remove");
  passes(push(work));
});

// P-PNG: a PNG under docs/assets/ passes without an allowlist line iff its chunks are only image and
// sRGB colour chunks and it is at most 2 MB (docs/specs/phase-1-see.md, DOCS-README-2). The PNGs are
// built from invented bytes (guard-fixture.mjs).

const srgb = chunk("sRGB", Buffer.from([0]));
const gama = chunk("gAMA", Buffer.from([0, 0, 0xb1, 0x8f]));
const chrm = chunk("cHRM", Buffer.alloc(32, 1));
const plte = chunk("PLTE", Buffer.alloc(12, 0x40));
const twoMB = 2 * 1024 * 1024;
// A 3 × 4 grey image (4 rows of 1 + 3 bytes) whose stored zlib stream is padded with empty blocks to
// make the file exactly 2 MB: 8 + 25 (IHDR) + 13 (sRGB) + 12 + (2 + 5 + 16 + 5 × 419,411 + 4) + 12.
const exactlyTwoMB = png(ihdr(0, 8, 3), srgb, chunk("IDAT", storedZlib(Buffer.alloc(16), 419_411)), iend);
// The raw size of IHDR's image: 52 for the default 4 × 4 RGB; 4 × (1 + 4) for a 4 × 4 8-bit palette
// image; 4 × (1 + 1) at 1 bit. A 9 × 9 16-bit RGBA image, Adam7-interlaced, has passes of 2 × 2,
// 1 × 2, 3 × 1, 2 × 3, 5 × 2, 4 × 5 and 9 × 4 pixels of 8 bytes, each row with its filter byte:
// 34 + 18 + 25 + 51 + 82 + 165 + 292 = 667.
const stream = deflateSync(Buffer.alloc(52));

const accepted = [
  ["the README images' shape (IHDR, sRGB, IDAT, IEND)", png(ihdr(), srgb, idat(), iend)],
  ["IHDR, IDAT and IEND only", png(ihdr(), idat(), iend)],
  ["gAMA and cHRM beside sRGB", png(ihdr(), gama, chrm, srgb, idat(), iend)],
  ["a palette image with PLTE", png(ihdr(3), plte, idat(Buffer.alloc(20)), iend)],
  ["an 8-bit palette of 256 entries (768 bytes)", png(ihdr(3, 8), chunk("PLTE", Buffer.alloc(768)), idat(Buffer.alloc(20)), iend)],
  ["a 1-bit palette of 2 entries", png(ihdr(3, 1), chunk("PLTE", Buffer.alloc(6)), idat(Buffer.alloc(8)), iend)],
  ["a suggested palette in a truecolour image", png(ihdr(2), srgb, plte, idat(), iend)],
  ["one stream over two IDAT chunks", png(ihdr(), chunk("IDAT", stream.subarray(0, 5)), chunk("IDAT", stream.subarray(5)), iend)],
  ["an empty IDAT beside the stream", png(ihdr(), idat(), chunk("IDAT"), iend)],
  ["16-bit RGBA, interlaced", png(chunk("IHDR", Buffer.from([0, 0, 0, 9, 0, 0, 0, 9, 16, 6, 0, 0, 1])), idat(Buffer.alloc(667)), iend)],
  ["8192 pixels wide", png(ihdr(0, 8, 8192), idat(Buffer.alloc(4 * 8193)), iend)],
  ["exactly 2 MB", exactlyTwoMB],
  // 8191 × 8192 8-bit grey: 8192 rows of 1 + 8191 bytes, exactly 64 MB inflated.
  ["exactly 64 MB of pixel data", png(chunk("IHDR", Buffer.from([0, 0, 0x1f, 0xff, 0, 0, 0x20, 0, 8, 0, 0, 0, 0])), idat(Buffer.alloc(64 * 1024 * 1024)), iend)],
];

test("P-PNG: the 2 MB case is 2 MB", () => {
  assert.equal(exactlyTwoMB.length, twoMB);
});

const refused = [
  ...["tEXt", "zTXt", "iTXt", "eXIf", "caBX", "pHYs", "iDOT", "iCCP", "tIME"].map((type) => [
    `a ${type} chunk`,
    png(ihdr(), chunk(type, Buffer.from("invented\u0000text")), idat(), iend),
    `a ${type} chunk`,
  ]),
  ["a chunk of a type not registered", png(ihdr(), chunk("quOL", Buffer.from("x")), idat(), iend), "an unregistered chunk"],
  ["a chunk type with a digit", png(ihdr(), chunk("ab1d", Buffer.from("x")), idat(), iend), "a malformed chunk type"],
  ["a bad CRC", png(ihdr(), chunk("IDAT", Buffer.alloc(20), { badCrc: true }), iend), "a chunk with a bad CRC"],
  ["data after IEND", Buffer.concat([png(ihdr(), idat(), iend), Buffer.from("trailing")]), "data after IEND"],
  ["a second IEND", png(ihdr(), idat(), iend, iend), "data after IEND"],
  ["a truncated chunk", png(ihdr(), idat(), iend).subarray(0, -3), "a truncated chunk"],
  ["a length past the end", Buffer.concat([signature, ihdr(), Buffer.from([0, 0, 0x10, 0, 0x49, 0x44, 0x41, 0x54])]), "a truncated chunk"],
  ["a length above 2^31 - 1", Buffer.concat([png(ihdr()), Buffer.from([0x80, 0, 0, 0, 0x49, 0x44, 0x41, 0x54, 0, 0, 0, 0])]), "a truncated chunk"],
  ["a JPEG", Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0, 0x10, 0x4a, 0x46, 0x49, 0x46]), "not a PNG"],
  ["a text file", Buffer.from("not an image\n"), "not a PNG"],
  ["an empty file", Buffer.alloc(0), "not a PNG"],
  ["one byte over 2 MB", Buffer.concat([exactlyTwoMB, Buffer.from([0])]), "larger than 2 MB"],
  ["IHDR not first", png(srgb, ihdr(), idat(), iend), "IHDR is not first"],
  ["the signature alone", signature, "IHDR is not first"],
  ["a second IHDR", png(ihdr(), ihdr(), idat(), iend), "a second IHDR"],
  ["an IHDR of the wrong length", png(chunk("IHDR", Buffer.alloc(12)), idat(), iend), "a bad IHDR chunk"],
  ["a zero width", png(ihdr(2, 8, 0), idat(), iend), "a bad IHDR chunk"],
  ["a width above 2^31 - 1", png(ihdr(2, 8, 0x80000000), idat(), iend), "a bad IHDR chunk"],
  ["a bit depth its colour type does not allow", png(ihdr(2, 4), idat(), iend), "a bad IHDR chunk"],
  ["an unknown colour type", png(ihdr(5), idat(), iend), "a bad IHDR chunk"],
  ["a zero height", png(chunk("IHDR", Buffer.from([0, 0, 0, 4, 0, 0, 0, 0, 8, 2, 0, 0, 0])), idat(), iend), "a bad IHDR chunk"],
  ["a compression method of 1", png(chunk("IHDR", Buffer.from([0, 0, 0, 4, 0, 0, 0, 4, 8, 2, 1, 0, 0])), idat(), iend), "a bad IHDR chunk"],
  ["a filter method of 1", png(chunk("IHDR", Buffer.from([0, 0, 0, 4, 0, 0, 0, 4, 8, 2, 0, 1, 0])), idat(), iend), "a bad IHDR chunk"],
  ["an interlace method of 2", png(chunk("IHDR", Buffer.from([0, 0, 0, 4, 0, 0, 0, 4, 8, 2, 0, 0, 2])), idat(), iend), "a bad IHDR chunk"],
  ["no IDAT", png(ihdr(), srgb, iend), "no IDAT"],
  ["no IEND", png(ihdr(), idat()), "no IEND"],
  ["IDAT chunks split by gAMA", png(ihdr(), idat(), gama, idat(), iend), "gAMA after PLTE or IDAT"],
  ["sRGB after PLTE", png(ihdr(3), plte, srgb, idat(), iend), "sRGB after PLTE or IDAT"],
  ["a second sRGB", png(ihdr(), srgb, srgb, idat(), iend), "a second sRGB"],
  ["an sRGB of length 2", png(ihdr(), chunk("sRGB", Buffer.from([0, 0])), idat(), iend), "a bad sRGB chunk"],
  ["an sRGB intent of 4", png(ihdr(), chunk("sRGB", Buffer.from([4])), idat(), iend), "a bad sRGB chunk"],
  ["a gAMA of length 3", png(ihdr(), chunk("gAMA", Buffer.alloc(3)), idat(), iend), "a bad gAMA chunk"],
  ["a cHRM of length 31", png(ihdr(), chunk("cHRM", Buffer.alloc(31)), idat(), iend), "a bad cHRM chunk"],
  ["PLTE after IDAT", png(ihdr(3), idat(), plte, iend), "PLTE after IDAT"],
  ["a second PLTE", png(ihdr(3), plte, plte, idat(), iend), "a second PLTE"],
  ["a PLTE in a grey image", png(ihdr(0), plte, idat(), iend), "a PLTE in a grey image"],
  ["a palette image without PLTE", png(ihdr(3), idat(), iend), "a palette image without PLTE"],
  ["a PLTE whose length is not a multiple of 3", png(ihdr(3), chunk("PLTE", Buffer.alloc(10)), idat(), iend), "a bad PLTE chunk"],
  ["a PLTE above 256 entries", png(ihdr(3), chunk("PLTE", Buffer.alloc(771)), idat(), iend), "a bad PLTE chunk"],
  ["an empty PLTE", png(ihdr(3), chunk("PLTE"), idat(), iend), "a bad PLTE chunk"],
  ["a 1-bit palette of 3 entries", png(ihdr(3, 1), chunk("PLTE", Buffer.alloc(9)), idat(), iend), "a bad PLTE chunk"],
  ["a 1-bit palette of 256 entries", png(ihdr(3, 1), chunk("PLTE", Buffer.alloc(768)), idat(), iend), "a bad PLTE chunk"],
  ["a PLTE in a grey image with alpha", png(ihdr(4), plte, idat(), iend), "a PLTE in a grey image"],
  ["an IEND with data", png(ihdr(), idat(), chunk("IEND", Buffer.from([0]))), "a bad IEND chunk"],
  // PR #109 round 1 (owner): IDAT must inflate to exactly the size IHDR implies, under a bound.
  ["a short stream", png(ihdr(), idat(Buffer.alloc(51)), iend), "image data shorter than its size"],
  ["a long stream", png(ihdr(), idat(Buffer.alloc(53)), iend), "image data longer than its size"],
  ["a stream one byte long under the bound", png(ihdr(), idat(Buffer.alloc(54)), iend), "image data longer than its size"],
  ["bytes after the stream's end", png(ihdr(), chunk("IDAT", Buffer.concat([stream, Buffer.from("invented")])), iend), "bytes after the image data"],
  ["a stream cut short", png(ihdr(), chunk("IDAT", stream.subarray(0, -3)), iend), "image data that does not inflate"],
  ["IDAT bytes that are not zlib", png(ihdr(), chunk("IDAT", Buffer.alloc(20, 0x78)), iend), "image data that does not inflate"],
  ["an empty IDAT alone", png(ihdr(), chunk("IDAT"), iend), "image data that does not inflate"],
  ["a bomb over the bound", png(ihdr(), idat(Buffer.alloc(64 * 1024 * 1024)), iend), "image data longer than its size"],
  ["text in place of pixels", png(ihdr(), chunk("IDAT", storedZlib(Buffer.from("invented text, not 52 bytes of pixels"))), iend), "image data shorter than its size"],
  ["8193 pixels wide", png(ihdr(0, 8, 8193), idat(Buffer.alloc(4 * 8194)), iend), "an image above 8192 pixels on a side"],
  ["8193 pixels high", png(chunk("IHDR", Buffer.from([0, 0, 0, 1, 0, 0, 0x20, 0x01, 8, 0, 0, 0, 0])), idat(Buffer.alloc(2 * 8193)), iend), "an image above 8192 pixels on a side"],
  // Post-review (architect): the inflated size itself is bounded, before inflating; no IDAT is read.
  ["8192 × 8192 8-bit grey, 8 KB over 64 MB", png(chunk("IHDR", Buffer.from([0, 0, 0x20, 0, 0, 0, 0x20, 0, 8, 0, 0, 0, 0])), idat(), iend), "an image above 64 MB of pixel data"],
  ["8192 × 8192 16-bit RGBA, about 537 MB", png(chunk("IHDR", Buffer.from([0, 0, 0x20, 0, 0, 0, 0x20, 0, 16, 6, 0, 0, 0])), idat(), iend), "an image above 64 MB of pixel data"],
  ["8192 × 8192 16-bit RGBA interlaced", png(chunk("IHDR", Buffer.from([0, 0, 0x20, 0, 0, 0, 0x20, 0, 16, 6, 0, 0, 1])), idat(), iend), "an image above 64 MB of pixel data"],
];

for (const [name, bytes] of accepted) {
  test(`P-PNG: ${name} is an accepted PNG`, () => {
    assert.equal(pngProblem(bytes, "100644"), null);
  });
}

for (const [name, bytes, reason] of refused) {
  test(`P-PNG: ${name} is refused as ${reason}`, () => {
    assert.equal(pngProblem(bytes, "100644"), reason);
  });
}

for (const mode of ["100755", "120000", undefined]) {
  test(`P-PNG: a valid PNG of mode ${mode} is not a regular file`, () => {
    assert.equal(pngProblem(png(ihdr(), srgb, idat(), iend), mode), "not a regular file");
  });
}

test("P-PNG: the README's tracked images are accepted", () => {
  const assets = join(dirname(fileURLToPath(import.meta.url)), "..", "docs", "assets");
  for (const name of ["today.png", "week.png", "lines.png", "line-detail.png", "time.png"]) {
    assert.equal(pngProblem(readFileSync(join(assets, name)), "100644"), null, name);
  }
});

test("P-PNG: an accepted PNG under docs/assets/ pushes without an allowlist line, at any depth", () => {
  const work = setUp();
  commit(work, "docs/assets/shot.png", png(ihdr(), srgb, idat(), iend), "image");
  commit(work, "docs/assets/more/shot.png", png(ihdr(), idat(), iend), "nested image");
  passes(push(work));
});

test("P-PNG: a refused PNG under docs/assets/ blocks with its reason and no text", () => {
  const work = setUp();
  commit(work, "docs/assets/shot.png", png(ihdr(), chunk("tEXt", Buffer.from(`Author\u0000${secret}`)), idat(), iend), "image");
  blocked(push(work), '"docs/assets/shot.png": not an accepted PNG: a tEXt chunk');
});

test("P-PNG: an accepted PNG outside docs/assets/ is still binary data", () => {
  const work = setUp();
  commit(work, "assets/shot.png", png(ihdr(), srgb, idat(), iend), "image");
  const result = push(work);
  blocked(result, '"assets/shot.png": binary data');
  assert.ok(!result.stderr.includes("docs/assets/ only"), `no hint outside docs/assets/:\n${result.stderr}`);
});

test("P-PNG: a PNG named .PNG under docs/assets/ is refused, the hint naming .png", () => {
  const work = setUp();
  commit(work, "docs/assets/shot.PNG", png(ihdr(), srgb, idat(), iend), "image");
  blocked(push(work), '"docs/assets/shot.PNG": binary data (under docs/assets/ only a checked .png file passes)');
});

test("P-PNG: another binary under docs/assets/ is refused with the hint; a text file is scanned as text", () => {
  const work = setUp();
  commit(work, "docs/assets/diagram.svg", "<svg><text>Demo</text></svg>\n", "svg");
  passes(push(work));
  commit(work, "docs/assets/shot.jpg", Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0]), "jpeg");
  blocked(push(work), '"docs/assets/shot.jpg": binary data (under docs/assets/ only a checked .png file passes)');
});

test("P-PNG: a text file under docs/assets/ holding an entry blocks by line", () => {
  const work = setUp();
  commit(work, "docs/assets/diagram.svg", `<svg><text>${secret}</text></svg>\n`, "svg");
  blocked(push(work), '"docs/assets/diagram.svg":1: a deny-list entry');
});

test("P-PNG: an accepted PNG whose name matches is blocked by its name", () => {
  const work = setUp();
  commit(work, `docs/assets/${secret}.png`, png(ihdr(), srgb, idat(), iend), "image");
  blocked(push(work), "a file name: a deny-list entry");
});

test("P-PNG: an accepted PNG committed as an executable is not a regular file", () => {
  const work = setUp();
  commit(work, "docs/assets/shot.png", png(ihdr(), srgb, idat(), iend), "image");
  ok(work, "update-index", "--chmod=+x", "--", "docs/assets/shot.png");
  ok(work, "commit", "-q", "-m", "executable");
  blocked(push(work), '"docs/assets/shot.png": not an accepted PNG: not a regular file');
});

test("P-PNG: a link at a .png path under docs/assets/ is not a regular file", () => {
  const work = setUp();
  mkdirSync(join(work.cwd, "docs", "assets"), { recursive: true });
  symlinkSync("../../README.md", join(work.cwd, "docs", "assets", "shot.png"));
  ok(work, "add", "--", "docs/assets/shot.png");
  ok(work, "commit", "-q", "-m", "link");
  blocked(push(work), '"docs/assets/shot.png": not an accepted PNG: not a regular file');
});

test("a missing installed allowlist blocks", () => {
  const work = setUp();
  rmSync(installed(work, "guard", "binary-allowlist.txt"));
  commit(work, "a.md", "clean\n", "clean");
  blocked(push(work), "binary-allowlist.txt");
});

test("an installed guard without commit-scan.mjs fails the push", () => {
  const work = setUp();
  rmSync(installed(work, "guard", "commit-scan.mjs"));
  commit(work, "a.md", `note by ${secret}\n`, "match");
  const result = push(work);
  assert.notEqual(result.status, 0, result.stderr);
  assert.ok(!result.stderr.toLowerCase().includes("quolltail"), result.stderr);
});

// A4: only what the remote reports counts as already there

test("a local remote-tracking ref does not hide a commit", () => {
  const work = setUp();
  commit(work, "a.md", `${secret}\n`, "hidden");
  ok(work, "update-ref", "refs/remotes/origin/hidden", "HEAD");
  commit(work, "b.md", "clean\n", "clean");
  blocked(push(work), '"a.md":1');
});

test("commits on the fetch URL do not count for another push URL", () => {
  const work = setUp();
  commit(work, "a.md", `${secret}\n`, "old");
  ok(work, "push", "-q", "--no-verify", "origin", "feature");
  const other = join(work.root, "other.git");
  ok(work, "init", "-q", "--bare", other);
  ok(work, "config", "remote.origin.pushurl", other);
  commit(work, "b.md", "clean\n", "new");
  blocked(push(work), '"a.md":1');
});

test("a remote main that moved after the fetch adds the fetch hint to a block", () => {
  const work = setUp();
  ok(work, "switch", "-q", "main");
  commit(work, "a.md", `${secret}\n`, "old, already public");
  ok(work, "push", "-q", "--no-verify", "origin", "main");
  ok(work, "fetch", "-q", "origin");
  ok(work, "switch", "-q", "-c", "fresh");
  commit(work, "b.md", "clean\n", "new");
  const other = { ...work, cwd: join(work.root, "other") };
  ok({ ...work, cwd: work.root }, "clone", "-q", work.remote, other.cwd);
  commit(other, "c.md", "later\n", "merged elsewhere");
  ok(other, "push", "-q", "origin", "main");
  const moved = push(work, "fresh");
  blocked(moved, '"a.md":1', "run git fetch origin, then push again");
  ok(work, "fetch", "-q", "origin");
  passes(push(work, "fresh"));
});

test("a block with nothing missing locally has no fetch hint", () => {
  const work = setUp();
  commit(work, "a.md", `${secret}\n`, "add");
  assert.doesNotMatch(push(work).stderr, /git fetch origin/);
});

// P-HR (owner's addition 3): nothing is pushed while a headless review's lock is live for the
// checkout, whatever the environment says, nor under MOONSHINE_HEADLESS.

function lock(work, wrapper) {
  const top = realpathSync(work.cwd);
  const ps = spawnSync("/bin/ps", ["-o", "lstart=", "-p", String(process.pid)], { env: { PATH: "/usr/bin:/bin", LC_ALL: "C", LANG: "C", TZ: "UTC0" }, encoding: "utf8" });
  const start = ps.status === 0 && ps.stdout.trim() !== "" ? ps.stdout.trim() : null;
  const value = { pr: "7", head: "a".repeat(40), session: "0a1b2c3d-0000-4000-8000-000000000003", top, sessionDir: join(work.root, "s"), wrapper: wrapper ?? { pid: process.pid, start } };
  writeFileSync(installed(work, "state", `review-${createHash("sha256").update(top).digest("hex").slice(0, 16)}.json`), JSON.stringify(value));
}

test("a live review lock blocks a push, with the variable unset", () => {
  const work = setUp();
  commit(work, "docs/a.md", "clean\n", "clean");
  lock(work);
  blocked(push(work), "headless review");
});

test("a stale review lock does not block a push", () => {
  const work = setUp();
  commit(work, "docs/a.md", "clean\n", "clean");
  const dead = Number(spawnSync(process.execPath, ["-e", "console.log(process.pid)"], { encoding: "utf8" }).stdout.trim());
  lock(work, { pid: dead, start: "x" });
  passes(push(work));
});

test("MOONSHINE_HEADLESS blocks a push, even when empty", () => {
  const work = setUp();
  commit(work, "docs/a.md", "clean\n", "clean");
  work.env = { ...work.env, MOONSHINE_HEADLESS: "" };
  blocked(push(work), "headless review");
});
