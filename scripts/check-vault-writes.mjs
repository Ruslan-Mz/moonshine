#!/usr/bin/env node
// No code path writes to the vault before the Write phase (ADR-0004, ADR-0014, ADR-0015).
// Searches the Swift sources of every target that can reach the vault for calls that write
// files, open a database, start a process or script, or change another app's run state, and
// fails on any outside the allowlist below. From the Write phase the `VaultWriter` implementation joins the allowlist. In `Apps`
// it also fails on anything that opens a URL: the app opens external URLs through one function
// with an allowlist of schemes (ADR-0015, amendment of 2026-10-10). Since S4-5 that function is
// `Links/LinkOpener.swift`: its two `NSWorkspace` calls (one opens a URL, one, since U-12,
// selects items in Finder), its one `openURL` line and the declaration that line calls are
// allowed there once each, and both scenes of
// `MoonShineApp.swift` must route links through it, outside comments.
//
// Another app's run state is the owner's machine, changed from the Act phase only: a member
// call to `terminate`, `forceTerminate`, `activate`, `hide` or `unhide` fails in every file
// (owner, 2026-11-08, PR #49 round 1). So does a signal sent by process id, `kill` or `killpg`
// (owner, 2026-11-08, S4-4c-2), or libproc's `proc_terminate` and `proc_signal` calls (owner,
// 2026-11-09, PR #50 rounds 1 and 2). The OmniFocus bridge stops its own `osascript` child after a
// timeout, with `terminate` and then `kill` after a grace period: the two allowed texts.
//
// Calendars are read-only until the Act phase (ADR-0012): EventKit may be imported only by
// `CalendarAdapter/SystemEventStore.swift`, in any import spelling; EventKitUI nowhere (its
// event editor saves by itself); no other file names an EventKit type (`EK…`); and that file
// calls none of EventKit's write or reminder names. `Array.remove` and the like elsewhere pass.
// The import and name rules also search the test folders (`MoonShineCore/Tests`,
// `Adapters/Tests`, the `*Tests` folders of `Apps`), so no test can reach a live store. A file
// that reaches the store through members without importing EventKit is stopped by the compiler
// (`MemberImportVisibility` on the CalendarAdapter target, and the store property is private).
//
// It is a text search over the names listed below: it catches a write added by accident, not
// one hidden on purpose. What it does not see: a call through a variable, a selector or a
// function reference; a C or framework function not listed; anything in a dependency;
// `bridge/snapshot.js` (JXA, OmniFocus only).
//
// What it reserves in the searched targets:
// - the C names below as unqualified calls (`remove(x)`); a declaration (`func remove(`) and a
//   member call (`items.remove(at:)`, `self.remove(x)`) pass;
// - the type names below anywhere in code, and in a comment that follows code on its line;
//   a line that is only a `//` comment is not searched for C names and type names, so prose
//   passes. Member calls (`.write(`, `.removeItem(`) are searched in comments too.
// A symbolic link under a searched folder is a finding: SwiftPM compiles what it points to, and
// the search does not follow it.
//
// Usage: node scripts/check-vault-writes.mjs [repository root]
// Exit 0 clean, 1 with `file:line: pattern` per finding, 2 when a required folder is missing.
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative, sep } from "node:path";

const required = ["MoonShineCore/Sources", "Adapters/Sources"];
// Searched when it exists. Only here are folders named `*Tests` left out: under the two
// required folders SwiftPM compiles such a folder into the product.
const optional = ["Apps"];

const opener = "Apps/Mac/Sources/Links/LinkOpener.swift";

// File plus exact text. The text is removed from each line of that file before the search, so
// an allowed call never hides another call on the same line or elsewhere in the file.
const allowed = {
  // The store: MoonShine's own data.
  // `moonshine-import timings` reads the app's store read-only (S4-4c-3).
  "Adapters/Sources/SQLiteStore/SQLiteStore.swift": [
    "DatabasePool(path: path)",
    "DatabaseQueue()",
    "DatabaseQueue(path: path, configuration: configuration)",
    // X4's live check: the app's store copied into a new file of its own; so does BK's backup.
    "DatabaseQueue(path: destination)",
  ],
  // The data folder that holds the stores (S4-4c-1).
  "Adapters/Sources/SQLiteStore/DataFolder.swift": [
    "FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)",
  ],
  // The store's copies (BK, owner 2026-12-21): made in a staging folder of the data folder, then
  // placed in the folder the owner chose, never in a vault or a checkout (`refusal`); deleted are
  // only its own files. And the export's one file, where the owner's save panel says.
  "Adapters/Sources/SQLiteStore/StoreCopier.swift": [
    "FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false)",
    "FileManager.default.removeItem(at: staging)",
    "FileManager.default.copyItem(at: staged, to: partial)",
    "FileManager.default.moveItem(at: partial, to: folder.appending(path: name.fileName))",
    "FileManager.default.removeItem(at: partial)",
    "FileManager.default.removeItem(at: leftover)",
    "FileManager.default.removeItem(at: old)",
    // Copies and exports are the owner's account's only (0600; owner, PR #110 round 1).
    "FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)",
    "open(path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)",
    "handle.write(contentsOf: Data(text.utf8))",
    "rename(path, file.path(percentEncoded: false))",
    "unlink(path)",
  ],
  // The measurement tool: its own store file, and a refusal printed to standard error.
  "Adapters/Sources/moonshine-import/MoonShineImport.swift": [
    "FileManager.default.removeItem(atPath: storePath + suffix)",
    "FileHandle.standardError.write(",
    // `workbook-import` (X4): a folder of its own inside the data folder for the store's copy.
    "FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: false)",
    "FileManager.default.removeItem(at: scratch)",
  ],
  // The mapping file: one read-only open that follows no link (S4-4c-2, PR #50 round 1).
  "Adapters/Sources/ObsidianAdapter/MappingFile.swift": [
    "open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)",
  ],
  // The shared bounded read of an outside file (the workbook, X1a; Health, H1): the same open.
  "Adapters/Sources/InputGuards/BoundedFile.swift": [
    "open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)",
  ],
  // The OmniFocus bridge runs `osascript`.
  "Adapters/Sources/OmniFocusAdapter/OmniFocusBridge.swift": [
    "let process = Process()",
    "process.terminate()",
    "kill(process.processIdentifier, SIGKILL)",
  ],
  // Today listens for a wake from sleep, to rebuild past midnight; it opens nothing (S4-4c-1).
  "Apps/Mac/Sources/SourceFeed.swift": [
    "(NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification)",
  ],
  // Live's change signals observe OmniFocus' activation, launch and quit; they open nothing
  // and change no app's run state (S4-4b-2).
  "Apps/Mac/Sources/Live/MacChangeSignals.swift": [
    "NSWorkspace.shared.notificationCenter",
    "NSWorkspace.applicationUserInfoKey",
    "NSWorkspace.didActivateApplicationNotification",
    "NSWorkspace.didDeactivateApplicationNotification",
    "NSWorkspace.didLaunchApplicationNotification",
    "NSWorkspace.didTerminateApplicationNotification",
  ],
  // The one opener (S4-5): its one URL call, its one Finder selection (U-12; ADR-0015, amendment
  // of 2026-12-29), and the root action that drops links from text, with the declaration of the
  // function it calls.
  [opener]: [
    "NSWorkspace.shared.open(url)",
    "NSWorkspace.shared.activateFileViewerSelecting(urls)",
    ".environment(\\.openURL, OpenURLAction { opener.openFromText($0) })",
    "func openFromText(_ url: URL) -> OpenURLAction.Result {",
  ],
};

// Allowed texts that may appear at most once in their file: a second copy would be a second way
// to open a URL that the allowlist above removes with the first (S4-5).
const allowedOnce = { [opener]: allowed[opener] };

// Both scenes route every link through the opener: the main window and Settings, each call
// inside its own scene's body (S4-5; PR #73 round 2).
const appFile = "Apps/Mac/Sources/MoonShineApp.swift";
const sceneRoots = [
  ["RootView", /\bWindowGroup\s*(?:\([^)]*\))?\s*\{/g, /RootView\(model: model\)\s*\.linksThroughOpener\(model\)/],
  ["SettingsView", /(?<![A-Za-z0-9_])Settings\s*\{/g, /SettingsView\(model: model\)\s*\.linksThroughOpener\(model\)/],
];

/// The source with its comments blanked, nested block comments included, line breaks kept;
/// with `blankStrings`, the contents of string literals too (PR #73 round 2).
function stripComments(source, blankStrings = false) {
  const blank = (char) => (char === "\n" ? "\n" : " ");
  let out = "";
  let i = 0;
  while (i < source.length) {
    if (source.startsWith("//", i)) {
      while (i < source.length && source[i] !== "\n") {
        out += " ";
        i += 1;
      }
    } else if (source.startsWith("/*", i)) {
      let depth = 0;
      do {
        if (source.startsWith("/*", i) || source.startsWith("*/", i)) {
          depth += source[i] === "/" ? 1 : -1;
          out += "  ";
          i += 2;
        } else {
          out += blank(source[i]);
          i += 1;
        }
      } while (i < source.length && depth > 0);
    } else if (/^#*"/.test(source.slice(i, i + 8))) {
      const hashes = /^#*/.exec(source.slice(i))[0];
      const multi = source.startsWith('"""', i + hashes.length);
      const quote = multi ? '"""' : '"';
      const close = quote + hashes;
      out += hashes + quote;
      i += hashes.length + quote.length;
      while (i < source.length && !source.startsWith(close, i) && (multi || source[i] !== "\n")) {
        const length = !hashes && source[i] === "\\" ? 2 : 1;
        const text = source.slice(i, i + length);
        out += blankStrings ? [...text].map(blank).join("") : text;
        i += length;
      }
      if (source.startsWith(close, i)) {
        out += close;
        i += close.length;
      }
    } else {
      out += source[i];
      i += 1;
    }
  }
  return out;
}

/// The bodies of the blocks that `opening` (ending at their `{`) starts, braces balanced.
function blockBodies(code, opening) {
  return [...code.matchAll(opening)].map((match) => {
    const start = match.index + match[0].length;
    let depth = 1;
    let end = start;
    while (end < code.length && depth > 0) {
      if (code[end] === "{") depth += 1;
      if (code[end] === "}") depth -= 1;
      end += 1;
    }
    return code.slice(start, end - 1);
  });
}

// The one file that may use EventKit, read-only.
const eventStore = "Adapters/Sources/CalendarAdapter/SystemEventStore.swift";

const names = (list) => list.join("|");
// A whole word: `Process`, not `ProcessInfo`.
const word = (list) => new RegExp(`(?<![A-Za-z0-9_])(?:${names(list)})(?![A-Za-z0-9_])`);
// A member call: `.removeItem(`.
const member = (list) => new RegExp(`\\.(?:${names(list)})\\s*\\(`);
// A C call: the name directly followed by `(`; not after a letter, digit, `_` or `.` (so
// `items.remove(at:)` passes), except after the module prefix `Darwin.`, `Glibc.` or
// `Foundation.`; not a declaration (`func remove(`).
const cCall = (list) =>
  new RegExp(
    `(?<![A-Za-z0-9_.])(?<!\\bfunc\\s+)(?:(?:Darwin|Glibc|Foundation)\\.)?(?:${names(list)})\\(`,
  );

// [name, pattern, searched in a line that is only a comment, only under this folder]
const patterns = [
  [
    "FileManager change",
    member([
      "createFile", "createDirectory", "removeItem", "moveItem", "copyItem", "replaceItem",
      "replaceItemAt", "linkItem", "createSymbolicLink", "trashItem", "setAttributes", "setUbiquitous",
    ]),
    true,
  ],
  ["write call", member(["write", "writeAll", "archiveRootObject"]), true],
  [
    "file handle for writing",
    word(["forWritingTo", "forWritingAtPath", "forUpdating", "forUpdatingAtPath", "FileDescriptor"]),
  ],
  ["writing type", word(["OutputStream", "FileWrapper", "NSFileCoordinator", "setResourceValues"])],
  [
    "C file call",
    cCall([
      "fopen", "freopen", "open", "openat", "creat", "write", "writev", "pwrite", "pwritev", "fwrite",
      "fputs", "fputc", "rename", "renameat", "renamex_np", "renameatx_np", "unlink", "unlinkat",
      "remove", "removefile", "mkdir", "mkdirat", "rmdir", "mkstemp", "mkstemps", "mkdtemp",
      "truncate", "ftruncate", "symlink", "symlinkat", "link", "linkat", "copyfile", "clonefile",
      "chmod", "fchmod", "chown", "fchown", "lchown",
    ]),
  ],
  [
    "app run state",
    member(["terminate", "forceTerminate", "activate", "hide", "unhide"]),
    true,
  ],
  [
    "signal by process id",
    cCall([
      "kill",
      "killpg",
      "proc_terminate",
      "proc_terminate_all_rsr",
      "proc_terminate_with_audittoken",
      "proc_terminate_delegate",
      "proc_signal_with_audittoken",
      "proc_signal_delegate",
    ]),
  ],
  ["database", word(["DatabasePool", "DatabaseQueue", "sqlite3_open", "sqlite3_open_v2"])],
  [
    "process or script",
    word([
      "Process", "NSTask", "posix_spawn", "posix_spawnp", "NSAppleScript", "NSUserAppleScriptTask",
      "NSUserUnixTask", "NSUserScriptTask", "NSUserAutomatorTask", "OSAScript", "NSWorkspace",
    ]),
  ],
  [
    "process or script",
    cCall(["system", "popen", "execv", "execve", "execvp", "execvP", "execl", "execle", "execlp"]),
  ],
  ["URL opener", word(["openURL", "OpenURLAction", "SFSafariViewController"]), false, "Apps"],
  // `Link(…)` and `Link<Text>(…)`; `NavigationLink`, `ShareLink` and `SettingsLink` pass.
  ["URL opener", /(?<![A-Za-z0-9_])Link\s*(?:<.*>)?\s*(?:\.init\s*)?\(|UIApplication\.shared\.open/, false, "Apps"],
  // Launch Services and Apple Events open URLs without NSWorkspace; web content navigates by
  // itself (S4-5).
  [
    "URL opener",
    word([
      "LSOpenCFURLRef", "LSOpenURLsWithRole", "LSOpenFromURLSpec", "LSOpenFSRef", "AESendMessage",
      "NSAppleEventDescriptor", "WKWebView", "WebView", "WebPage", "NSTextView",
    ]),
    false,
    "Apps",
  ],
  // Links inside text open through SwiftUI's or AppKit's own link handling: markdown parsed into
  // an attributed string, a link attribute (set, subscripted, in a dictionary literal, added or
  // in a container), or a markdown link target in a string (`](https:`, `](<https:`, an autolink
  // `<https://`). A call such as `handlers[0](value: 1)` passes: the colon is followed by a space
  // (S4-5; PR #73 round 1). A wrapped key starts its own line (`.link: url`; PR #73 round 2).
  [
    "URL opener",
    new RegExp(
      [
        /AttributedString\s*(?:\.init\s*)?\(\s*markdown:/,
        /Key\.link(?![A-Za-z0-9_])/,
        /\.link\s*=(?!=)/,
        /\[\s*\.link\s*\]/,
        /[[,]\s*\.link\s*:/,
        /^\s*\.link\s*:/,
        /addAttribute\s*\(\s*\.link\b/,
        /\.link\s*\(/,
        /\]\(\s*<?\s*[A-Za-z][A-Za-z0-9+.-]*:(?!\s)/,
        /<[A-Za-z][A-Za-z0-9+.-]*:\/\//,
      ]
        .map((part) => part.source)
        .join("|"),
    ),
    false,
    "Apps",
  ],
];

// Every import spelling `scripts/check-core-imports.sh` accepts: block comments before the
// import and before the name, attributes (`@preconcurrency`), access modifiers, a symbol kind
// (`import class EventKit.EKEventStore`), backticks.
const importOf = (module) =>
  new RegExp(
    "(^|;)\\s*(/\\*[^*]*\\*/\\s*)*" +
      "((@[A-Za-z_]+(\\s*\\([^)]*\\))?|public|package|internal|fileprivate|private)\\s+)*" +
      "import\\s+(/\\*[^*]*\\*/\\s*)*((typealias|struct|class|enum|protocol|let|var|func)\\s+)?" +
      `(/\\*[^*]*\\*/\\s*)*\`?${module}\`?([^A-Za-z0-9_]|$)`,
  );
// EventKit's writes and reminder access, as member calls (`store.save(`) and bare calls (`save(`
// inside an extension).
const calendarWrites = [
  "save", "remove", "commit", "saveCalendar", "removeCalendar", "saveReminder", "removeReminder",
  "requestWriteOnlyAccessToEvents", "requestFullAccessToReminders",
];
// An app test runs inside the app, outside the sandbox: it reaches the system's calendars only
// through the adapter, so it names neither the adapter nor its live types (CLAUDE.md rule 5;
// S4-3d). The app's sources build the live provider in `AppModel.production()` only.
const isAppTest = (file) =>
  file.startsWith("Apps/") && file.split("/").slice(1, -1).some((part) => part.endsWith("Tests"));
// [name, pattern, searched in a line that is only a comment, applies to this file, also in tests]
const calendarPatterns = [
  [
    "live calendar in an app test",
    new RegExp(`${importOf("CalendarAdapter").source}|${word(["EventKitCalendarProvider", "SystemEventStore"]).source}`),
    false,
    isAppTest,
    true,
  ],
  ["EventKit import", importOf("EventKit"), false, (file) => file !== eventStore, true],
  ["EventKitUI import", importOf("EventKitUI"), false, () => true, true],
  ["EventKit name", word(["EK[A-Z][A-Za-z0-9_]*"]), false, (file) => file !== eventStore, true],
  [
    "calendar write",
    new RegExp(
      `${member(calendarWrites).source}|${cCall(calendarWrites).source}|requestAccess\\s*\\(\\s*to:`,
    ),
    true,
    (file) => file === eventStore,
    false,
  ],
];
// Test folders: searched for the calendar import and name rules only.
const testRoots = ["MoonShineCore/Tests", "Adapters/Tests"];

/// Swift files under `dir`, and every symbolic link (a finding, never followed).
function walk(dir, skipTests) {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = join(dir, entry.name);
    if (entry.isSymbolicLink()) return [{ path, link: true }];
    if (entry.isDirectory()) {
      const skipped = entry.name === ".build" || (skipTests && entry.name.endsWith("Tests"));
      return skipped ? [] : walk(path, skipTests);
    }
    return entry.isFile() && entry.name.endsWith(".swift") ? [{ path }] : [];
  });
}

const root = process.argv[2] ?? ".";
const isFolder = (path) => existsSync(path) && statSync(path).isDirectory();
const missing = required.filter((dir) => !isFolder(join(root, dir)));
if (missing.length > 0) {
  console.error(`check-vault-writes: not a folder: ${missing.join(", ")}`);
  process.exit(2);
}

const findings = [];
for (const dir of [...required, ...optional.filter((dir) => isFolder(join(root, dir)))]) {
  for (const { path, link } of walk(join(root, dir), optional.includes(dir))) {
    const file = relative(root, path).split(sep).join("/");
    if (link) {
      findings.push(`${file}: symbolic link`);
      continue;
    }
    const source = readFileSync(path, "utf8");
    for (const allow of allowedOnce[file] ?? []) {
      if (source.split(allow).length > 2) findings.push(`${file}: allowed text more than once`);
    }
    if (file === appFile) {
      // A call in a comment, in a conditional branch or outside its scene does not count
      // (PR #73 rounds 1 and 2).
      const code = stripComments(source, true);
      if (/^\s*#if\b/m.test(code)) findings.push(`${file}: conditional compilation in the scene file`);
      for (const [scene, opening, call] of sceneRoots) {
        const bodies = blockBodies(code, opening);
        if (bodies.length === 0 || bodies.some((body) => !call.test(body))) {
          findings.push(`${file}: ${scene} without the opener`);
        }
      }
    }
    if (file.startsWith("Apps/")) {
      // `addAttribute(` wrapped before its `.link` key, as swift-format wraps a long call; the
      // one-line form is a line pattern below (PR #73 round 2).
      const code = stripComments(source);
      for (const match of code.matchAll(/addAttribute\s*\(\s*\.link\b/g)) {
        if (!match[0].includes("\n")) continue;
        findings.push(`${file}:${code.slice(0, match.index).split("\n").length}: URL opener`);
      }
    }
    source.split("\n").forEach((text, index) => {
      const line = (allowed[file] ?? []).reduce((rest, allow) => rest.split(allow).join(" "), text);
      const comment = line.trimStart().startsWith("//");
      for (const [name, pattern, inComments, only] of patterns) {
        if (comment && !inComments) continue;
        if (only && !file.startsWith(`${only}/`)) continue;
        if (pattern.test(line)) findings.push(`${file}:${index + 1}: ${name}`);
      }
      searchCalendar(file, line, index, false);
    });
  }
}

function searchCalendar(file, line, index, inTest) {
  const comment = line.trimStart().startsWith("//");
  for (const [name, pattern, inComments, applies, inTests] of calendarPatterns) {
    if ((comment && !inComments) || !applies(file) || (inTest && !inTests)) continue;
    if (pattern.test(line)) findings.push(`${file}:${index + 1}: ${name}`);
  }
}

const testFiles = [
  ...testRoots.filter((dir) => isFolder(join(root, dir))).flatMap((dir) => walk(join(root, dir), false)),
  ...(isFolder(join(root, "Apps"))
    ? walk(join(root, "Apps"), false).filter(({ path }) =>
        relative(join(root, "Apps"), path).split(sep).slice(0, -1).some((part) => part.endsWith("Tests")),
      )
    : []),
];
for (const { path, link } of testFiles) {
  const file = relative(root, path).split(sep).join("/");
  if (link) {
    findings.push(`${file}: symbolic link`);
    continue;
  }
  readFileSync(path, "utf8").split("\n").forEach((line, index) => searchCalendar(file, line, index, true));
}

if (findings.length > 0) {
  console.log(
    "Calls that can write outside MoonShine's own data (no vault writes before the Write phase, no calendar writes before the Act phase):",
  );
  console.log(findings.join("\n"));
  process.exit(1);
}
console.log("Vault writes: clean");
