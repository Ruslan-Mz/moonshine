// Throwaway repositories for the guard tests (pre-push, gh-post, install-guard). Each has a bare
// `origin` whose `main` holds copies of scripts/guard/, scripts/install-guard.sh and the build's
// scripts/xcbuild.sh, scripts/check-project-scripts.mjs and scripts/xcbuild-run.mjs, which the installer installs from. git reads no global or system config. Every deny-list entry in the tests
// is invented.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { cpSync, mkdirSync, mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { deflateSync } from "node:zlib";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const scripts = dirname(fileURLToPath(import.meta.url));

export const secret = "Zephyrine Quolltail";
export const vault = "Obsidian" + "V"; // spelled in two parts so this file passes the guard itself

/// The folder name Claude Code gives a project: every character but A-Z, a-z and 0-9 becomes `-`.
export function slug(path) {
  return path.replace(/[^A-Za-z0-9]/g, "-");
}

export function environment(home, extra = {}) {
  const env = { ...process.env, HOME: home, GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1", ...extra };
  // Either would send the install outside the temporary HOME.
  if (!("MOONSHINE_GUARD_DIR" in extra)) delete env.MOONSHINE_GUARD_DIR;
  if (!("MOONSHINE_SCRATCH_BASE" in extra)) delete env.MOONSHINE_SCRATCH_BASE;
  if (!("MOONSHINE_ORIGIN_URL" in extra)) delete env.MOONSHINE_ORIGIN_URL;
  return env;
}

export function git(work, ...args) {
  return spawnSync(
    "git",
    ["-c", "user.name=Test", "-c", "user.email=test@example.invalid", "-c", "init.defaultBranch=main", ...args],
    { cwd: work.cwd, env: environment(work.home, work.env), encoding: "utf8" },
  );
}

export function ok(work, ...args) {
  const result = git(work, ...args);
  assert.equal(result.status, 0, `git ${args.join(" ")}\n${result.stderr}`);
  return result.stdout;
}

export function commit(work, path, content, message) {
  mkdirSync(dirname(join(work.cwd, path)), { recursive: true });
  writeFileSync(join(work.cwd, path), content);
  ok(work, "add", "--", path);
  ok(work, "commit", "-q", "-m", message);
}

/// A working repository on `main` with the guard committed and pushed to a bare `origin`, and
/// fetched. `env` is added to every git and installer run.
export function repository({ env = {} } = {}) {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "guard-")));
  const home = join(root, "home");
  mkdirSync(home);
  const work = { root, home, env, cwd: join(root, "work"), remote: join(root, "remote.git") };
  ok({ ...work, cwd: root }, "init", "-q", "--bare", work.remote);
  ok({ ...work, cwd: root }, "init", "-q", work.cwd);
  ok(work, "remote", "add", "origin", work.remote);
  cpSync(join(scripts, "guard"), join(work.cwd, "scripts", "guard"), { recursive: true });
  for (const file of ["install-guard.sh", "xcbuild.sh", "check-project-scripts.mjs", "xcbuild-run.mjs"]) {
    cpSync(join(scripts, file), join(work.cwd, "scripts", file));
  }
  writeFileSync(join(work.cwd, "README.md"), "hello\n");
  ok(work, "add", "-A");
  ok(work, "commit", "-q", "-m", "first");
  ok(work, "push", "-q", "origin", "main");
  ok(work, "fetch", "-q", "origin");
  return work;
}

/// Writes a deny-list next to the repository and returns its path.
export function denyListFile(work, text) {
  const path = join(work.root, "deny-list.txt");
  writeFileSync(path, text);
  return path;
}

/// Runs the installer under test (the one the fixture's main holds a copy of) from `cwd`, the
/// repository by default, as main's installer runs: from outside the checkout. The fixture's bare
/// repository stands in for the GitHub one. `extra` is added to the installer's environment.
export function install(work, args, cwd = work.cwd, extra = {}) {
  return spawnSync("/bin/sh", [join(scripts, "install-guard.sh"), ...args], {
    cwd,
    env: environment(work.home, { MOONSHINE_ORIGIN_URL: work.remote, ...work.env, ...extra }),
    encoding: "utf8",
  });
}

/// The installed guard folder in the temporary HOME.
export function installed(work, ...parts) {
  return join(work.home, ".config", "moonshine", ...parts);
}

// Invented PNGs for the P-PNG tests (pre-push, guard-scan). The CRC is computed here independently
// of commit-scan.mjs's own table.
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

export const pngSignature = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

/// One chunk: length, type, data and its CRC (or a wrong one).
export function chunk(type, data = Buffer.alloc(0), { badCrc = false } = {}) {
  const head = Buffer.alloc(8);
  head.writeUInt32BE(data.length, 0);
  head.write(type, 4, "latin1");
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE((crc32(Buffer.concat([head.subarray(4), data])) ^ (badCrc ? 1 : 0)) >>> 0);
  return Buffer.concat([head, data, crc]);
}

/// An IHDR of a 4-pixel-high image: colour type, bit depth, width.
export function ihdr(colourType = 2, depth = 8, width = 4) {
  const data = Buffer.from([0, 0, 0, 0, 0, 0, 0, 4, depth, colourType, 0, 0, 0]);
  data.writeUInt32BE(width, 0);
  return chunk("IHDR", data);
}

/// An IDAT holding `raw` (each row's filter byte and pixels) deflated: 52 bytes fit the default
/// IHDR (4 rows of 1 + 4 × 3 bytes).
export const idat = (raw = Buffer.alloc(52)) => chunk("IDAT", deflateSync(raw));

function adler32(bytes) {
  let [a, b] = [1, 0];
  for (const byte of bytes) {
    a = (a + byte) % 65521;
    b = (b + a) % 65521;
  }
  return ((b << 16) | a) >>> 0;
}

/// A zlib stream of `raw` in one stored block, followed by `empty` empty stored blocks: a stream of a
/// chosen length.
export function storedZlib(raw, empty = 0) {
  const block = (data, last) => {
    const head = Buffer.from([last ? 1 : 0, 0, 0, 0, 0]);
    head.writeUInt16LE(data.length, 1);
    head.writeUInt16LE(~data.length & 0xffff, 3);
    return Buffer.concat([head, data]);
  };
  const blocks = [block(raw, empty === 0)];
  for (let n = 1; n <= empty; n += 1) blocks.push(block(Buffer.alloc(0), n === empty));
  const sum = Buffer.alloc(4);
  sum.writeUInt32BE(adler32(raw));
  return Buffer.concat([Buffer.from([0x78, 0x01]), ...blocks, sum]);
}
export const iend = chunk("IEND");
export const png = (...chunks) => Buffer.concat([pngSignature, ...chunks]);
