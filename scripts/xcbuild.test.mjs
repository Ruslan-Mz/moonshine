// Tests for scripts/xcbuild.sh, the one way to build the Mac app (H1c): node --test scripts/xcbuild.test.mjs
// Each test runs an installed copy (the script, the check and the runner, as the guard installer
// copies them) in a temporary repository folder, with stub `xcodegen`, `xcodebuild` and `caffeinate`
// and a `node` stub that logs and runs this node. Started: /bin/sh, the stubs, node, and the tools
// the script and the stubs start from /usr/bin and /bin (dirname, cmp, rm, mkdir, cp, id, getconf,
// env, find, sleep) (CLAUDE.md rule 5).
import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import {
  appendFileSync,
  chmodSync,
  cpSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  realpathSync,
  rmSync,
  symlinkSync,
  utimesSync,
  writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

const scripts = dirname(fileURLToPath(import.meta.url));
const files = ["xcbuild.sh", "check-project-scripts.mjs", "xcbuild-run.mjs"];
const tracked = "CODE_SIGN_IDENTITY = -\nCODE_SIGN_STYLE = Manual\n";
// P-GX: per-test limits for `test` only.
const timeouts = "-test-timeouts-enabled YES -default-test-execution-time-allowance 120 -maximum-test-execution-time-allowance 300 ";
const xcodebuildArgs = (action) =>
  `xcodebuild -project MoonShine.xcodeproj -scheme MoonShineMac -destination platform=macOS,arch=arm64 -derivedDataPath DerivedData -onlyUsePackageVersionsFromResolvedFile ${action === "test" ? timeouts : ""}${action}`;

function stub(path, body) {
  writeFileSync(path, `#!/bin/sh\n${body}\n`);
  chmodSync(path, 0o755);
}

/// A repository folder with the build's inputs and its own scripts/, an installed copy of the two
/// scripts, and the stubs.
function setUp() {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "xcbuild-")));
  const repo = join(root, "repo");
  const installed = join(root, "guard");
  const bin = join(root, "bin");
  for (const dir of [repo, installed, bin, join(repo, "scripts"), join(repo, "Configs"), join(repo, "Adapters"), join(repo, "Apps")]) {
    mkdirSync(dir, { recursive: true });
  }
  writeFileSync(join(repo, "project.yml"), "name: MoonShine\n");
  writeFileSync(join(repo, "Configs", "Signing.xcconfig"), tracked);
  writeFileSync(join(repo, "Adapters", "Package.resolved"), '{ "pins": [] }\n');
  for (const file of files) {
    cpSync(join(scripts, file), join(repo, "scripts", file));
    cpSync(join(scripts, file), join(installed, file));
  }
  // The stubs name the log by its path, so the caller's environment holds only what a test passes.
  const log = join(root, "log");
  writeFileSync(log, "");
  stub(join(bin, "node"), `echo node >> '${log}'\nexec '${process.execPath}' "$@"`);
  stub(
    join(bin, "xcodegen"),
    `echo "xcodegen $*" >> '${log}'\n/usr/bin/env > '${root}/env-xcodegen'\nmkdir -p MoonShine.xcodeproj\n[ -z "\${FAIL_XCODEGEN:-}" ]`,
  );
  // SLOW_XCODEBUILD: the build writes its pid and waits as a hung run does, in the same process.
  // STUBBORN_XCODEBUILD: it ignores TERM and starts a grandchild that ignores it too, as a test host
  // can (P-GX round 1). SLEEP_XCODEBUILD=<s>: it runs that long, then succeeds.
  stub(
    join(bin, "xcodebuild"),
    [
      `echo "xcodebuild $*" >> '${log}'`,
      `/usr/bin/env > '${root}/env-xcodebuild'`,
      `if [ -n "\${STUBBORN_XCODEBUILD:-}" ]; then trap '' TERM; /bin/sleep 60 & echo $! > '${root}/grandchild'; echo $$ > '${root}/pid'; wait; exit 0; fi`,
      `if [ -n "\${SLOW_XCODEBUILD:-}" ]; then echo $$ > '${root}/pid'; exec /bin/sleep 60; fi`,
      `[ -z "\${SLEEP_XCODEBUILD:-}" ] || /bin/sleep "$SLEEP_XCODEBUILD"`,
      `[ -z "\${FAIL_XCODEBUILD:-}" ] || exit "$FAIL_XCODEBUILD"`,
    ].join("\n"),
  );
  stub(join(bin, "caffeinate"), `echo "caffeinate $*" >> '${log}'\nshift\nexec "$@"`);
  stub(join(bin, "xcrun"), `echo "xcrun $*" >> '${log}'`);
  return { root, repo, installed, bin, log, searchOnly: [] };
}

function run(work, args, { cwd = work.repo, env = {}, timeout } = {}) {
  const result = spawnSync("/bin/sh", [join(work.installed, "xcbuild.sh"), ...args], {
    cwd,
    env: { PATH: `${work.bin}:/usr/bin:/bin`, HOME: work.root, ...env },
    encoding: "utf8",
    timeout,
  });
  return { ...result, log: readFileSync(work.log, "utf8").split("\n").filter(Boolean) };
}

/// Runs `body` on a fresh setUp and removes it afterwards; an async body is awaited first.
function withWork(body) {
  const work = setUp();
  const clean = () => {
    for (const path of work.searchOnly) chmodSync(path, 0o755);
    rmSync(work.root, { recursive: true, force: true });
  };
  let result;
  try {
    result = body(work);
  } catch (error) {
    clean();
    throw error;
  }
  if (typeof result?.then === "function") return result.finally(clean);
  clean();
  return result;
}

for (const action of ["build", "test"]) {
  test(`${action}: the check, a fresh project, the pin and xcodebuild, in that order`, () => {
    withWork((work) => {
      const result = run(work, [action]);
      assert.equal(result.status, 0, result.stderr);
      assert.deepEqual(result.log, [
        "node",
        `xcodegen generate --spec ${work.repo}/project.yml`,
        "node",
        `caffeinate -i ${xcodebuildArgs(action)}`,
        xcodebuildArgs(action),
      ]);
      const pinned = join(work.repo, "MoonShine.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved");
      assert.equal(readFileSync(pinned, "utf8"), '{ "pins": [] }\n');
      assert.ok(!result.stderr.includes("warning"), result.stderr);
    });
  });
}

for (const args of [
  [],
  ["build", "test"],
  ["archive"],
  ["build --quiet"],
  ["-allowProvisioningUpdates"],
  ["summary", "/elsewhere"],
]) {
  test(`${JSON.stringify(args)} is refused and runs nothing`, () => {
    withWork((work) => {
      const result = run(work, args);
      assert.equal(result.status, 2);
      assert.ok(result.stderr.includes("usage"), result.stderr);
      assert.deepEqual(result.log, []);
    });
  });
}

test("it runs only from the repository root, and not on a linked project.yml", () => {
  withWork((work) => {
    const below = run(work, ["build"], { cwd: join(work.repo, "Apps") });
    assert.equal(below.status, 2);
    assert.deepEqual(below.log, []);
    writeFileSync(join(work.root, "elsewhere.yml"), "name: MoonShine\n");
    rmSync(join(work.repo, "project.yml"));
    symlinkSync(join(work.root, "elsewhere.yml"), join(work.repo, "project.yml"));
    const linked = run(work, ["build"]);
    assert.equal(linked.status, 2);
    assert.deepEqual(linked.log, []);
  });
});

test("a finding of the check stops the build before XcodeGen", () => {
  withWork((work) => {
    writeFileSync(join(work.repo, "project.yml"), "name: Shine\n");
    const result = run(work, ["build"]);
    assert.equal(result.status, 1);
    assert.ok(result.stdout.includes("the project is named MoonShine"), result.stdout);
    assert.deepEqual(result.log, ["node"]);
  });
});

test("a tree finding stops the build and never names a link's target", () => {
  withWork((work) => {
    const outside = join(work.root, "secret-target");
    mkdirSync(outside);
    symlinkSync(outside, join(work.repo, "Apps", "Resources"));
    mkdirSync(join(work.repo, "Shine.xcodeproj"));
    const result = run(work, ["test"]);
    assert.equal(result.status, 1);
    assert.ok(result.stdout.includes("Apps/Resources: a symbolic link"), result.stdout);
    assert.ok(result.stdout.includes("Shine.xcodeproj: a project or workspace other than"), result.stdout);
    assert.ok(!`${result.stdout}${result.stderr}`.includes("secret-target"));
    assert.deepEqual(result.log, ["node"]);
  });
});

test("a failing XcodeGen runs no xcodebuild", () => {
  withWork((work) => {
    const result = run(work, ["build"], { env: { FAIL_XCODEGEN: "1" } });
    assert.notEqual(result.status, 0);
    assert.deepEqual(result.log, ["node", `xcodegen generate --spec ${work.repo}/project.yml`]);
  });
});

test("xcodebuild's failure is the script's", () => {
  withWork((work) => {
    const result = run(work, ["test"], { env: { FAIL_XCODEBUILD: "1" } });
    assert.equal(result.status, 1);
    assert.equal(result.log.at(-1), xcodebuildArgs("test"));
  });
});

test("whatever a session planted in the generated project is gone before XcodeGen runs", () => {
  withWork((work) => {
    const scheme = join(work.repo, "MoonShine.xcodeproj/xcuserdata/me.xcuserdatad/xcschemes/MoonShineMac.xcscheme");
    mkdirSync(dirname(scheme), { recursive: true });
    writeFileSync(scheme, "<Scheme><BuildAction><PreActions/></BuildAction></Scheme>\n");
    assert.equal(run(work, ["build"]).status, 0);
    assert.ok(!existsSync(scheme));
  });
});

test("an edited checkout copy warns and never runs: the installed copy does", () => {
  withWork((work) => {
    // The checkout's check would pass anything; the installed one still finds the name.
    writeFileSync(join(work.repo, "scripts", "check-project-scripts.mjs"), "process.exit(0);\n");
    appendFileSync(join(work.repo, "scripts", "xcbuild.sh"), "\n# edited\n");
    writeFileSync(join(work.repo, "project.yml"), "name: Shine\n");
    const result = run(work, ["build"]);
    assert.equal(result.status, 1);
    for (const file of ["xcbuild.sh", "check-project-scripts.mjs"]) {
      assert.ok(result.stderr.includes(`the installed ${file} differs from this checkout's scripts/${file}`), result.stderr);
    }
    assert.ok(!result.stderr.includes("the installed xcbuild-run.mjs differs"), result.stderr);
    assert.ok(result.stderr.includes("Reinstall the guard after the change is merged"), result.stderr);
    assert.ok(result.stdout.includes("the project is named MoonShine"), result.stdout);
  });
});

// The owner's env -i run (2026-11-07): XcodeGen needs the user name, which env -i drops.
// The shell itself sets PWD, OLDPWD, SHLVL and _, so they are left out of the comparison; so is
// __CF_USER_TEXT_ENCODING, which CoreFoundation in node adds on macOS from the user's own settings,
// never from the caller (P-GX: xcodebuild now starts from node).

function systemTemp() {
  const result = spawnSync("/usr/bin/getconf", ["DARWIN_USER_TEMP_DIR"], { encoding: "utf8" });
  return result.status === 0 && result.stdout.trim() !== "" ? result.stdout.trim() : "/tmp";
}

test("XcodeGen and xcodebuild get exactly HOME, PATH, USER, LOGNAME, TMPDIR and LANG, from the system", () => {
  withWork((work) => {
    const caller = { USER: "someone-else", LOGNAME: "someone-else", TMPDIR: "/elsewhere", LANG: "C" };
    const result = run(work, ["build"], { env: caller });
    assert.equal(result.status, 0, result.stderr);
    const user = spawnSync("/usr/bin/id", ["-un"], { encoding: "utf8" }).stdout.trim();
    for (const tool of ["xcodegen", "xcodebuild"]) {
      const seen = Object.fromEntries(
        readFileSync(join(work.root, `env-${tool}`), "utf8")
          .split("\n")
          .filter(Boolean)
          .map((line) => [line.slice(0, line.indexOf("=")), line.slice(line.indexOf("=") + 1)])
          .filter(([name]) => !["PWD", "OLDPWD", "SHLVL", "_", "__CF_USER_TEXT_ENCODING"].includes(name)),
      );
      assert.deepEqual(seen, {
        HOME: work.root,
        PATH: `${work.bin}:/usr/bin:/bin`,
        USER: user,
        LOGNAME: user,
        TMPDIR: systemTemp(),
        LANG: "en_US.UTF-8",
      }, tool);
    }
  });
});

// PR #47 round 1.

test("a missing Adapters/Package.resolved stops the build before xcodebuild", () => {
  withWork((work) => {
    rmSync(join(work.repo, "Adapters", "Package.resolved"));
    const result = run(work, ["build"]);
    assert.notEqual(result.status, 0);
    assert.ok(!result.log.some((line) => line.startsWith("xcodebuild")), result.log.join("\n"));
  });
});

// /usr/bin and /bin hold no node on macOS; a runner that has one there cannot run this test.
const nodeInSystemFolders = ["/usr/bin/node", "/bin/node"].some((path) => existsSync(path));

test("without node on PATH the build stops with a reinstall hint", { skip: nodeInSystemFolders && "node in /usr/bin or /bin" }, () => {
  withWork((work) => {
    rmSync(join(work.bin, "node"));
    const result = run(work, ["build"]);
    assert.equal(result.status, 2);
    assert.ok(result.stderr.includes("node is not on PATH"), result.stderr);
    assert.ok(result.stderr.includes("reinstall the guard"), result.stderr);
    assert.deepEqual(result.log, []);
  });
});

/// Result bundles under DerivedData/Logs/Test, each older than the next.
function withResults(work, names) {
  const folder = join(work.repo, "DerivedData", "Logs", "Test");
  mkdirSync(folder, { recursive: true });
  names.forEach((name, index) => {
    mkdirSync(join(folder, name));
    const time = new Date(Date.UTC(2026, 10, 6, 12, index));
    utimesSync(join(folder, name), time, time);
  });
  return folder;
}

test("summary reads the newest result bundle, runs no check and no build", () => {
  withWork((work) => {
    const folder = withResults(work, ["Test-B.xcresult", "Test-C.xcresult", "Test-A.xcresult"]);
    const result = run(work, ["summary"]);
    assert.equal(result.status, 0, result.stderr);
    assert.deepEqual(result.log, [
      `xcrun xcresulttool get test-results summary --path ${join(folder, "Test-A.xcresult")} --compact`,
    ]);
  });
});

test("summary without results says to run the tests first", () => {
  withWork((work) => {
    const result = run(work, ["summary"]);
    assert.equal(result.status, 2);
    assert.ok(result.stderr.includes("no test results"), result.stderr);
    assert.deepEqual(result.log, []);
  });
});

test("summary refuses a link anywhere on the bundle's path or inside it, and never names a target", () => {
  const cases = [
    ["DerivedData", (work, outside) => {
      rmSync(join(work.repo, "DerivedData"), { recursive: true });
      symlinkSync(outside, join(work.repo, "DerivedData"));
    }],
    ["DerivedData/Logs", (work, outside) => {
      rmSync(join(work.repo, "DerivedData", "Logs"), { recursive: true });
      symlinkSync(outside, join(work.repo, "DerivedData", "Logs"));
    }],
    ["DerivedData/Logs/Test", (work, outside) => {
      rmSync(join(work.repo, "DerivedData", "Logs", "Test"), { recursive: true });
      symlinkSync(outside, join(work.repo, "DerivedData", "Logs", "Test"));
    }],
    ["a result bundle is a symbolic link", (work, outside, folder) => {
      const link = join(folder, "Test-Z.xcresult");
      symlinkSync(outside, link);
      const time = new Date(Date.UTC(2026, 10, 7));
      utimesSync(outside, time, time);
    }],
    ["the newest result bundle", (work, outside, folder) => {
      symlinkSync(join(outside, "Info.plist"), join(folder, "Test-A.xcresult", "Info.plist"));
    }],
  ];
  for (const [named, plant] of cases) {
    withWork((work) => {
      const folder = withResults(work, ["Test-A.xcresult"]);
      const outside = join(work.root, "secret-target");
      mkdirSync(join(outside, "Logs", "Test", "Test-S.xcresult"), { recursive: true });
      plant(work, outside, folder);
      const result = run(work, ["summary"]);
      assert.equal(result.status, 2, `${named}: ${result.stderr}`);
      assert.ok(result.stderr.includes(named), result.stderr);
      assert.ok(!`${result.stdout}${result.stderr}`.includes("secret-target"), result.stderr);
      assert.deepEqual(result.log, []);
    });
  }
});

// PR #47 round 2.

test("summary refuses a linked bundle before it looks at the target: older or dangling, the same outcome", () => {
  for (const target of ["older", "dangling"]) {
    withWork((work) => {
      const folder = withResults(work, ["Test-A.xcresult"]);
      const outside = join(work.root, "secret-target");
      if (target === "older") {
        mkdirSync(outside);
        const time = new Date(Date.UTC(2020, 0, 1));
        utimesSync(outside, time, time);
      }
      symlinkSync(outside, join(folder, "Test-B.xcresult"));
      const result = run(work, ["summary"]);
      assert.equal(result.status, 2, `${target}: ${result.stderr}`);
      assert.ok(result.stderr.includes("a result bundle is a symbolic link"), result.stderr);
      assert.ok(!`${result.stdout}${result.stderr}`.includes("secret-target"), result.stderr);
      assert.deepEqual(result.log, []);
    });
  }
});

// Root lists every folder, so this test skips as root.
test("summary refuses a bundle it cannot list, or one with a folder it cannot list", { skip: process.getuid?.() === 0 && "root" }, () => {
  for (const locked of ["Test-A.xcresult", "Test-A.xcresult/Data"]) {
    withWork((work) => {
      const folder = withResults(work, ["Test-A.xcresult"]);
      const outside = join(work.root, "secret-target");
      mkdirSync(outside);
      mkdirSync(join(folder, "Test-A.xcresult", "Data"));
      symlinkSync(join(outside, "Info.plist"), join(folder, locked, "Info.plist"));
      chmodSync(join(folder, locked), 0o100);
      work.searchOnly.push(join(folder, locked));
      const result = run(work, ["summary"]);
      assert.equal(result.status, 2, `${locked}: ${result.stderr}`);
      assert.ok(result.stderr.includes("cannot list the newest result bundle"), result.stderr);
      assert.deepEqual(result.log, []);
    });
  }
});

// P-GX (owner, 2026-11-28): a test run sat for 4.5 h after the lid closed. The build runs under
// caffeinate, in its own process group, within a time limit of its own.

function gone(pid) {
  try {
    process.kill(pid, 0);
    return false;
  } catch (error) {
    return error.code === "ESRCH";
  }
}

/// Polls until the pid is gone, bounded against the runner's 10 s grace; returns the wait in ms.
function waitGone(pid) {
  const start = Date.now();
  while (!gone(pid) && Date.now() - start < 15_000) spawnSync("/bin/sleep", ["0.1"]);
  return Date.now() - start;
}

function stubPid(work, name = "pid") {
  return Number(readFileSync(join(work.root, name), "utf8").trim());
}

// Bounds a run against what a broken one waits for (the stub's 60 s), well above a working one's.
const brokenRunMs = 40_000;

test("a build past the time limit stops with exit 5, one reason line, and nothing left running", () => {
  withWork((work) => {
    const result = run(work, ["test"], { env: { SLOW_XCODEBUILD: "1", MOONSHINE_XCBUILD_TEST_LIMIT: "1" }, timeout: brokenRunMs });
    assert.equal(result.error, undefined, "the run outlived its limit");
    assert.equal(result.status, 5, result.stderr);
    const reasons = result.stderr.split("\n").filter((line) => line.includes("time limit"));
    assert.deepEqual(reasons, [
      "xcbuild: stopped at the time limit of 1 awake seconds, lowered for a test; nothing more ran. A closed lid or a test host that cannot start leaves a run waiting (CLAUDE.md → Commands).",
    ]);
    const waited = waitGone(stubPid(work));
    console.log(`the stub was gone after ${waited} ms`);
    assert.ok(gone(stubPid(work)), "the build's process is still running");
  });
});

for (const [name, env, status] of [
  ["a build inside the limit", {}, 0],
  ["a failing build inside the limit", { FAIL_XCODEBUILD: "65" }, 65],
]) {
  test(`${name} keeps its own status and leaves nothing waiting on the output`, () => {
    withWork((work) => {
      const start = Date.now();
      // A watcher left holding the output would keep spawnSync waiting up to the limit (60 s).
      const result = spawnSync("/bin/sh", [join(work.installed, "xcbuild.sh"), "build"], {
        cwd: work.repo,
        env: { PATH: `${work.bin}:/usr/bin:/bin`, HOME: work.root, MOONSHINE_XCBUILD_TEST_LIMIT: "60", ...env },
        encoding: "utf8",
        timeout: 30_000,
      });
      console.log(`${name}: ${Date.now() - start} ms`);
      assert.equal(result.error, undefined, "the run waited on the output");
      assert.equal(result.status, status, result.stderr);
      assert.ok(!result.stderr.includes("time limit"), result.stderr);
    });
  });
}

test("a build that ignores TERM, and its grandchild, are gone after the grace, with exit 5", () => {
  withWork((work) => {
    const start = Date.now();
    const result = run(work, ["test"], { env: { STUBBORN_XCODEBUILD: "1", MOONSHINE_XCBUILD_TEST_LIMIT: "1" }, timeout: brokenRunMs });
    const took = Date.now() - start;
    console.log(`the stubborn build ended after ${took} ms`);
    assert.equal(result.error, undefined, "the run outlived its limit and grace");
    assert.equal(result.status, 5, result.stderr);
    assert.ok(took >= 10_000, "it ended before the 10 s grace: TERM alone cannot end it");
    for (const name of ["pid", "grandchild"]) {
      const waited = waitGone(stubPid(work, name));
      console.log(`${name} gone after ${waited} ms`);
      assert.ok(gone(stubPid(work, name)), `the build's ${name} is still running`);
    }
  });
});

/// Starts `xcbuild test` on the slow stub; resolves once the stub build runs.
async function startSlow(work, env = {}) {
  const child = spawn("/bin/sh", [join(work.installed, "xcbuild.sh"), "test"], {
    cwd: work.repo,
    env: { PATH: `${work.bin}:/usr/bin:/bin`, HOME: work.root, SLOW_XCODEBUILD: "1", ...env },
    stdio: "ignore",
  });
  const closed = new Promise((resolve) => child.on("close", (code, signal) => resolve({ code, signal })));
  const start = Date.now();
  while (!existsSync(join(work.root, "pid")) && Date.now() - start < 15_000) await new Promise((resolve) => setTimeout(resolve, 100));
  assert.ok(existsSync(join(work.root, "pid")), "the stub build never started");
  return { child, closed };
}

/// The promise's value, or "timed out" after `ms`.
function bounded(promise, ms) {
  let timer;
  return Promise.race([promise, new Promise((resolve) => (timer = setTimeout(() => resolve("timed out"), ms)))]).finally(() => clearTimeout(timer));
}

for (const [signal, code] of [
  ["SIGTERM", 143],
  ["SIGINT", 130],
  ["SIGHUP", 129],
  ["SIGQUIT", 131],
]) {
  test(`${signal} to the runner stops the build's process group first, then exits ${code}`, async () => {
    await withWork(async (work) => {
      const { child, closed } = await startSlow(work);
      const start = Date.now();
      child.kill(signal);
      const ended = await bounded(closed, brokenRunMs);
      console.log(`${signal}: the runner ended after ${Date.now() - start} ms`);
      assert.notEqual(ended, "timed out", "the runner waited for the build to end by itself");
      assert.equal(ended.code, code);
      const waited = waitGone(stubPid(work));
      console.log(`the stub was gone after ${waited} ms`);
      assert.ok(gone(stubPid(work)), "the build's process outlived the signal");
    });
  });
}

// A runner killed outright cannot forward anything: the group's watch ends the build (round 1).
test("SIGKILL to the runner still ends the build's process group", async () => {
  await withWork(async (work) => {
    const { child, closed } = await startSlow(work);
    child.kill("SIGKILL");
    const ended = await bounded(closed, brokenRunMs);
    assert.notEqual(ended, "timed out");
    assert.equal(ended.signal, "SIGKILL");
    const waited = waitGone(stubPid(work));
    console.log(`the stub was gone after ${waited} ms`);
    assert.ok(gone(stubPid(work)), "the build outlived its killed runner");
  });
});

// A value read loosely would be about 1 s, so the 2 s build would stop early with exit 5.
for (const value of ["0", "-1", "abc", "01", "1e0", "0x1", "+1", "1.0", " 1", "1 ", "99999", "1800"]) {
  test(`a test limit of ${JSON.stringify(value)} is ignored: the build runs to its end`, () => {
    withWork((work) => {
      const result = run(work, ["build"], { env: { MOONSHINE_XCBUILD_TEST_LIMIT: value, SLEEP_XCODEBUILD: "2" } });
      assert.equal(result.status, 0, result.stderr);
      assert.ok(!result.stderr.includes("time limit"), result.stderr);
    });
  });
}

test("the runner alone: no command is a usage error, and a bad limit keeps 1800 s", () => {
  const runner = join(scripts, "xcbuild-run.mjs");
  const none = spawnSync(process.execPath, [runner], { encoding: "utf8" });
  assert.equal(none.status, 2);
  assert.ok(none.stderr.includes("usage"), none.stderr);
  for (const value of ["01", "1e0", "0x1"]) {
    const result = spawnSync(process.execPath, [runner, "/bin/sleep", "2"], {
      env: { PATH: "/usr/bin:/bin", MOONSHINE_XCBUILD_TEST_LIMIT: value },
      encoding: "utf8",
    });
    assert.equal(result.status, 0, `${value} stopped the run early: ${result.stderr}`);
  }
});
