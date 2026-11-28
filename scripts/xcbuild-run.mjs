// The last step of scripts/xcbuild.sh: runs xcodebuild (under caffeinate when the script found it)
// in its own process group, within a time limit (P-GX, owner 2026-11-28: a test run sat for 4.5 h
// after the lid closed and its test host lost the display). node's timers are monotonic, so the
// limit counts awake minutes if they stand still while the Mac sleeps, which is not yet seen on a
// live sleep (the owner's live check). Exit 5 is the limit, decided by its own timer, never by the
// wall clock; otherwise the command's own status, or 128 + n for a signal. A signal to the runner
// (INT, TERM, HUP, QUIT) goes to the whole group first, and the runner exits only after the
// command has. A runner killed outright cannot forward anything, so a watch in the group, which
// waits on a pipe from the runner, ends the group when the pipe closes without the runner's last
// word (round 1). Installed next to xcbuild.sh, like the project check.
// Tests: node --test scripts/xcbuild.test.mjs
import { spawn } from "node:child_process";
import { constants } from "node:os";

const limitMs = 1_800_000;
const graceMs = 10_000;
// Tests lower the limit, in whole seconds; any other value, or one not below the limit, is ignored.
const asked = process.env.MOONSHINE_XCBUILD_TEST_LIMIT ?? "";
const runMs = /^[1-9][0-9]{0,3}$/.test(asked) ? Math.min(limitMs, Number(asked) * 1000) : limitMs;

const [command, ...args] = process.argv.slice(2);
if (!command) {
  process.stderr.write("usage: xcbuild-run.mjs <command> [<argument>…]\n");
  process.exit(2);
}

// The group's first process: it starts the watch in the background, closes the pipe for the
// command and becomes the command. The watch ignores the signals the runner sends the group, and
// leaves at the runner's `done`; on a closed pipe without it, it stops the group as the limit does.
const watch = [
  "( trap '' INT TERM HUP QUIT",
  "  read -r word <&3 || word=",
  '  [ "$word" = done ] && exit 0',
  `  kill -TERM 0; /bin/sleep ${graceMs / 1000}; kill -KILL 0 ) < /dev/null > /dev/null 2>&1 &`,
  "exec 3<&-",
  'exec "$@"',
].join("\n");
const child = spawn("/bin/sh", ["-c", watch, "sh", command, ...args], {
  detached: true,
  stdio: ["inherit", "inherit", "inherit", "pipe"],
});
const pipe = child.stdio[3];
pipe.on("error", () => {
  // the watch is gone already
});
const group = (signal) => {
  try {
    process.kill(-child.pid, signal);
  } catch {
    // gone already
  }
};
let timedOut = false;
let stopping = null;
const timers = [];
const stop = (signal) => {
  group(signal);
  timers.push(setTimeout(() => group("SIGKILL"), graceMs));
};
timers.push(
  setTimeout(() => {
    timedOut = true;
    stop("SIGTERM");
  }, runMs),
);
for (const name of ["SIGINT", "SIGTERM", "SIGHUP", "SIGQUIT"]) {
  process.on(name, () => {
    stopping ??= name;
    stop(name);
  });
}
child.on("error", () => {
  process.stderr.write(`xcbuild: ${command} could not be started.\n`);
  process.exit(2);
});
child.on("exit", (code, signal) => {
  timers.forEach(clearTimeout);
  if (timedOut || stopping) group("SIGKILL");
  if (timedOut) {
    const named = runMs === limitMs ? "30 awake minutes" : `${runMs / 1000} awake seconds, lowered for a test`;
    process.stderr.write(
      `xcbuild: stopped at the time limit of ${named}; nothing more ran. A closed lid or a test host that cannot start leaves a run waiting (CLAUDE.md → Commands).\n`,
    );
    process.exit(5);
  }
  if (stopping) process.exit(128 + constants.signals[stopping]);
  // The runner's last word, so the watch leaves what the build left running alone, as before P-GX.
  const status = code ?? 128 + constants.signals[signal];
  setTimeout(() => process.exit(status), 1_000);
  pipe.end("done\n", () => process.exit(status));
});
