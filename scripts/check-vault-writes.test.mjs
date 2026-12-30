// Tests for check-vault-writes.mjs on throwaway folders: node --test scripts/check-vault-writes.test.mjs
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

const script = join(dirname(fileURLToPath(import.meta.url)), "check-vault-writes.mjs");
const repository = dirname(dirname(fileURLToPath(import.meta.url)));
const store = "Adapters/Sources/SQLiteStore/SQLiteStore.swift";
const tool = "Adapters/Sources/moonshine-import/MoonShineImport.swift";
const dataFolder = "Adapters/Sources/SQLiteStore/DataFolder.swift";
const copier = "Adapters/Sources/SQLiteStore/StoreCopier.swift";
const bridge = "Adapters/Sources/OmniFocusAdapter/OmniFocusBridge.swift";
const adapter = "Adapters/Sources/ObsidianAdapter/A.swift";
const app = "Apps/MoonShineMac/Sources/A.swift";
const signals = "Apps/Mac/Sources/Live/MacChangeSignals.swift";
const mapping = "Adapters/Sources/ObsidianAdapter/MappingFile.swift";
const boundedFile = "Adapters/Sources/InputGuards/BoundedFile.swift";

function run(root) {
  return spawnSync("node", [script, root], { encoding: "utf8" });
}

/// A throwaway repository with the two required folders and the given files.
function repositoryWith(files, folders = ["MoonShineCore/Sources", "Adapters/Sources"]) {
  const root = mkdtempSync(join(tmpdir(), "vault-writes-"));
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

function fails(line, where = adapter, rule = "") {
  const result = check({ [where]: `import Foundation\n${line}\n` });
  assert.equal(result.status, 1, `${line}\n${result.stdout}${result.stderr}`);
  assert.match(result.stdout, new RegExp(`${where.replaceAll(".", "\\.")}:2: ${rule}`), line);
}

function passes(line, where = adapter) {
  const result = check({ [where]: `import Foundation\n${line}\n` });
  assert.equal(result.status, 0, `${line}\n${result.stdout}${result.stderr}`);
  assert.match(result.stdout, /clean/);
}

const fileManager = [
  "createFile", "createDirectory", "removeItem", "moveItem", "copyItem", "replaceItem", "replaceItemAt",
  "linkItem", "createSymbolicLink", "trashItem", "setAttributes", "setUbiquitous",
];
const cCalls = [
  "fopen", "freopen", "open", "openat", "creat", "write", "writev", "pwrite", "pwritev", "fwrite", "fputs",
  "fputc", "rename", "renameat", "renamex_np", "renameatx_np", "unlink", "unlinkat", "remove", "removefile",
  "mkdir", "mkdirat", "rmdir", "mkstemp", "mkstemps", "mkdtemp", "truncate", "ftruncate", "symlink",
  "symlinkat", "link", "linkat", "copyfile", "clonefile", "chmod", "fchmod", "chown", "fchown", "lchown",
  "system", "popen", "execv", "execve", "execvp", "execvP", "execl", "execle", "execlp",
];

test("reading code passes", () => {
  passes(
    [
      "let handle = try FileHandle(forReadingFrom: url)",
      "let data = try Data(contentsOf: url)",
      "let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: keys)",
      "let name = ProcessInfo.processInfo.processName",
      "try await writer.write { db in }",
      "let rewritten = text; let overwrite = true",
    ].join("\n"),
  );
});

test("every FileManager change fails", () => {
  for (const name of fileManager) {
    fails(`try FileManager.default.${name}(at: url)`);
    fails(`try manager.${name} (at: url)`);
  }
});

test("every way to write a file fails", () => {
  for (const line of [
    "try data.write(to: url)",
    "try text.write(toFile: path, atomically: true, encoding: .utf8)",
    "handle.write(data)",
    "FileHandle.standardError.write(data)",
    "try descriptor.writeAll(bytes)",
    "NSKeyedArchiver.archiveRootObject(object, toFile: path)",
    "let fd = try FileDescriptor.open(FilePath(path), .writeOnly, options: [.create, .truncate])",
    "var descriptor: FileDescriptor",
    "let handle = try FileHandle(forWritingTo: url)",
    "let handle = FileHandle(forWritingAtPath: path)",
    "let handle = try FileHandle(forUpdating: url)",
    "let handle = FileHandle(forUpdatingAtPath: path)",
    "let stream = OutputStream(url: url, append: false)",
    "let wrapper = FileWrapper(regularFileWithContents: data)",
    "let coordinator = NSFileCoordinator()",
    "try url.setResourceValues(values)",
  ]) {
    fails(line);
  }
});

test("a C call fails bare, after a module prefix and mid-line", () => {
  for (const name of cCalls) {
    fails(`${name}(path)`);
    fails(`  let result = ${name}(path, 0)`);
    fails(`if (${name}(path) == 0) {}`);
    for (const module of ["Darwin", "Glibc", "Foundation"]) fails(`_ = ${module}.${name}(path)`);
  }
});

test("a member, a declaration or another name with the same letters passes", () => {
  for (const name of cCalls) {
    // `.write(` is a member rule of its own: it fails after a dot too.
    if (name !== "write") {
      passes(`items.${name}(at: 0)`);
      passes(`self.${name}(path)`);
      passes(`Other.${name}(path)`);
    }
    passes(`func ${name}(_ id: Int) {}`);
    passes(`  public mutating func  ${name}(_ id: Int) {}`);
    passes(`let re${name}_x = 1; my_${name}(path)`);
    // The name must touch its parenthesis: prose such as "a link (see below)" is not a call.
    passes(`let text = "the parent ${name} (a wikilink)"`);
  }
  // A declaration does not excuse a call after it on the same line.
  fails("func remove(_ id: Int) { unlink(path) }");
});

test("a database fails", () => {
  for (const line of [
    "let pool = try DatabasePool(path: path)",
    "let queue = try DatabaseQueue()",
    "let queue: DatabaseQueue",
    "sqlite3_open(path, &db)",
    "sqlite3_open_v2(path, &db, flags, nil)",
  ]) {
    fails(line);
  }
  passes("let writer: any DatabaseWriter");
});

test("a process or a script fails in every form", () => {
  for (const line of [
    "let process = Process()",
    "try Process.run(url, arguments: [])",
    "var child: Process?",
    "let task = NSTask()",
    "posix_spawn(&pid, path, nil, nil, argv, nil)",
    "posix_spawnp(&pid, path, nil, nil, argv, nil)",
    'let script = NSAppleScript(source: "x")',
    "let task = try NSUserAppleScriptTask(url: url)",
    "let task = try NSUserUnixTask(url: url)",
    "let task = try NSUserScriptTask(url: url)",
    "let task = try NSUserAutomatorTask(url: url)",
    "let script = OSAScript(source: source)",
    "NSWorkspace.shared.open(url)",
  ]) {
    fails(line);
  }
});

test("a call that changes another app's run state fails in every file", () => {
  const handler = (call) =>
    `center.addObserver(forName: name, object: nil, queue: .main) { note in (note.userInfo?[key] as? NSRunningApplication)${call} }`;
  for (const call of ["?.terminate()", "?.forceTerminate()", "?.activate(options: [])", "?.hide()", "?.unhide()"]) {
    for (const where of [adapter, app, signals, bridge]) fails(handler(call), where, "app run state");
  }
  for (const line of [
    "_ = app.terminate()",
    "app.activate()",
    "NSApp.activate(ignoringOtherApps: true)",
    "_ = running.first?.forceTerminate ()",
    "/// Then app.hide() it.",
  ]) {
    fails(line, app, "app run state");
  }
  passes("func terminate() {}");
  passes("let hidden = view.hidden()");
});

test("a signal by process id fails in every file", () => {
  // libproc's terminate and signal calls take a process id too (owner, 2026-11-09, PR #50 rounds
  // 1 and 2); `proc_terminate_all_rsr` signals every process of a kind.
  for (const name of [
    "kill",
    "killpg",
    "proc_terminate",
    "proc_terminate_all_rsr",
    "proc_terminate_with_audittoken",
    "proc_terminate_delegate",
    "proc_signal_with_audittoken",
    "proc_signal_delegate",
  ]) {
    for (const where of [adapter, app, signals, bridge, "MoonShineCore/Sources/MoonShineCore/A.swift"]) {
      fails(`${name}(pid, SIGTERM)`, where, "signal by process id");
      fails(`  _ = Darwin.${name}(pid, SIGKILL)`, where, "signal by process id");
    }
    passes(`process.${name}(pid)`);
    passes(`func ${name}(_ pid: Int32) {}`);
    passes(`// Then ${name}(pid, SIGKILL) after the grace period.`);
  }
});

test("a line that is only a comment is searched for member calls, not for names", () => {
  passes("/// Process the snapshot in one pass.");
  passes("  // Follows the note's parent link (a wikilink) to the artifact, then remove(it).");
  passes("// let process = Process()");
  fails("// try data.write(to: url)");
  fails("/// See FileManager.default.removeItem(at: url).");
  // A comment after code is part of a code line.
  fails("let x = 1 // Process the rest later");
});

test("an allowed text passes in its own file only", () => {
  passes("try self.init(writer: DatabasePool(path: path), timeZone: timeZone)", store);
  passes("try self.init(writer: DatabaseQueue(), timeZone: timeZone)", store);
  // The read-only open of `moonshine-import timings` (S4-4c-3), in the store's file only.
  passes("      let queue = try DatabaseQueue(path: path, configuration: configuration)", store);
  fails("let queue = try DatabaseQueue(path: path, configuration: configuration)", tool, "database");
  fails("let queue = try DatabaseQueue(path: other, configuration: configuration)", store, "database");
  passes("try FileManager.default.removeItem(atPath: storePath + suffix)", tool);
  passes('FileHandle.standardError.write(Data((refusal + "\\n").utf8))', tool);
  passes("let process = Process()", bridge);
  // The runner stops its own `osascript` child after a timeout.
  passes("        process.terminate()", bridge);
  fails("process.terminate()", adapter, "app run state");
  fails("process.terminate()", app, "app run state");
  fails("app.terminate()", bridge, "app run state");
  fails("process.terminate(); app.terminate()", bridge, "app run state");
  // After the grace period the runner kills its own child, by its process id.
  passes("          kill(process.processIdentifier, SIGKILL)", bridge);
  fails("kill(process.processIdentifier, SIGKILL)", adapter, "signal by process id");
  fails("kill(process.processIdentifier, SIGKILL)", app, "signal by process id");
  fails("kill(other, SIGKILL)", bridge, "signal by process id");
  fails("kill(process.processIdentifier, SIGKILL); kill(pid, SIGTERM)", bridge, "signal by process id");
  // The mapping file is opened once, read-only, without following a link (PR #50 round 1).
  passes("    let descriptor = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)", mapping);
  fails("let descriptor = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)", adapter, "C file call");
  fails("let descriptor = open(path, O_RDWR | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)", mapping, "C file call");
  fails("let descriptor = open(path, O_RDONLY)", mapping, "C file call");
  // The shared bounded read opens the same way (X1a).
  passes("    let descriptor = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)", boundedFile);
  fails("let descriptor = open(path, O_WRONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)", boundedFile, "C file call");
  fails("let descriptor = open(path, O_RDONLY | O_CREAT)", boundedFile, "C file call");
  passes("try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)", dataFolder);
  fails("try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)", store);
  fails("try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)", tool);
  fails("try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)", dataFolder);
  fails("try self.init(writer: DatabasePool(path: path), timeZone: timeZone)", tool);
  fails("try FileManager.default.removeItem(atPath: storePath + suffix)", store);
  fails("let process = Process()", "Adapters/Sources/ObsidianAdapter/ObsidianVault.swift");
  fails("FileHandle.standardError.write(data)", bridge);
  // The store's copies and the export's file (BK), in the copier's file only.
  for (const line of [
    "try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: false)",
    "try FileManager.default.copyItem(at: staged, to: partial)",
    "try FileManager.default.moveItem(at: partial, to: folder.appending(path: name.fileName))",
    "try FileManager.default.removeItem(at: old)",
    "try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)",
    "let descriptor = open(path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)",
    "try handle.write(contentsOf: Data(text.utf8))",
    "guard rename(path, file.path(percentEncoded: false)) == 0 else {",
    "unlink(path)",
  ]) {
    passes(line, copier);
    for (const where of [store, adapter, app]) fails(line, where);
  }
  fails("try FileManager.default.removeItem(at: folder)", copier, "FileManager change");
  fails("try Data(text.utf8).write(to: vault, options: .atomic)", copier, "write call");
  fails("let descriptor = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0o644)", copier, "C file call");
  const observed = [
    "center: NotificationCenter = NSWorkspace.shared.notificationCenter,",
    "let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,",
    "case NSWorkspace.didActivateApplicationNotification: .frontmost",
    "NSWorkspace.didDeactivateApplicationNotification,",
    "case NSWorkspace.didLaunchApplicationNotification: .background",
    "NSWorkspace.didTerminateApplicationNotification,",
  ];
  for (const line of observed) {
    passes(line, signals);
    fails(line, app);
  }
  fails("NSWorkspace.shared.open(url)", signals);
  fails("NSWorkspace.didActivateApplicationNotification; NSWorkspace.shared.open(url)", signals);
});

test("an allowed file fails on any other call, also on the same line", () => {
  fails("try data.write(to: vault)", tool);
  fails("FileHandle.standardError.write(data); try data.write(to: vault)", tool);
  fails("try FileManager.default.removeItem(atPath: folder)", tool);
  fails("try FileManager.default.removeItem(at: url)", tool);
  fails("let pool = try DatabasePool(path: other)", store);
  fails("let process = Process(); try Process.run(url, arguments: [])", bridge);
});

test("everything SwiftPM compiles under the required folders is searched; build folders are not", () => {
  fails("try data.write(to: url)", "Adapters/Sources/SomeTests/T.swift");
  fails("try data.write(to: url)", "Adapters/Sources/ObsidianAdapter/GoldenTests/B.swift");
  fails("try data.write(to: url)", "MoonShineCore/Sources/MoonShineCore/Services/A.swift");
  passes("try data.write(to: url)", "MoonShineCore/Sources/MoonShineCore/notes.md");
  const result = check({
    "Adapters/Sources/.build/checkouts/B.swift": "try data.write(to: url)\n",
    "Adapters/Tests/ObsidianAdapterTests/T.swift": "try data.write(to: url)\n",
    "MoonShineCore/Tests/T.swift": "try data.write(to: url)\n",
  });
  assert.equal(result.status, 0, result.stdout + result.stderr);
});

test("a symbolic link under a searched folder is a finding, file or folder", () => {
  for (const [target, link] of [
    ["Elsewhere/B.swift", "Adapters/Sources/ObsidianAdapter/B.swift"],
    ["Elsewhere", "MoonShineCore/Sources/Linked"],
    ["Elsewhere/B.swift", "Apps/MoonShineMac/B.swift"],
  ]) {
    const root = repositoryWith({ "Elsewhere/B.swift": "let x = 1\n", "Apps/MoonShineMac/A.swift": "let y = 2\n" });
    mkdirSync(dirname(join(root, link)), { recursive: true });
    symlinkSync(join(root, target), join(root, link));
    const result = run(root);
    assert.equal(result.status, 1, `${link}\n${result.stdout}${result.stderr}`);
    assert.match(result.stdout, new RegExp(`${link.replaceAll(".", "\\.")}: symbolic link`));
  }
});

test("Apps is searched when it exists, its test folders are not, and it is not required", () => {
  fails("try data.write(to: url)", app);
  passes("let x = 1", app);
  passes("try data.write(to: url)", "Apps/MoonShineMacTests/A.swift");
  passes("try data.write(to: url)", "Apps/MoonShineMac/UITests/A.swift");
  assert.equal(check({}).status, 0);
});

test("in Apps anything that opens a URL fails; elsewhere those names are free", () => {
  const openers = [
    "@Environment(\\.openURL) private var openURL",
    "openURL(url)",
    "let action = OpenURLAction { _ in .handled }",
    'Link("Open in Obsidian", destination: url)',
    "Link(destination: url) { Text(title) }",
    "UIApplication.shared.open(url)",
    "let safari = SFSafariViewController(url: url)",
  ];
  for (const line of openers) {
    fails(line, app);
    passes(line, adapter);
  }
  fails("NSWorkspace.shared.open(url)", app);
  passes("ShareLink(item: text)", app);
  passes("NavigationLink(value: line) { Text(line.name) }", app);
  passes("let scenes = UIApplication.shared.connectedScenes", app);
  passes("SettingsLink { Label(title, systemImage: name) }", app);
  // Incoming URLs are not opened by the app.
  passes(".onOpenURL { url in handle(url) }", app);
});

test("S4-5: a generic Link, Launch Services, Apple Events and web views open URLs in Apps", () => {
  const openers = [
    "Link<Text>(destination: url) { Text(title) }",
    "Link <Label<Text, Image>> (destination: url) { label }",
    "LSOpenCFURLRef(url as CFURL, nil)",
    "LSOpenURLsWithRole(urls, .all, nil, nil, nil, 0)",
    "LSOpenFromURLSpec(&spec, nil)",
    "LSOpenFSRef(&ref, nil)",
    "AESendMessage(&event, nil, 0, 0)",
    "let event = NSAppleEventDescriptor(eventClass: a, eventID: b, targetDescriptor: c, returnID: 0, transactionID: 0)",
    "let view = WKWebView(frame: .zero)",
    "WebView(url: url)",
    "let page = WebPage()",
    "let view = NSTextView(frame: .zero)",
    // An explicit `.init` (PR #73 round 1).
    "Link.init(destination: url) { Text(title) }",
  ];
  for (const line of openers) {
    fails(line, app, "URL opener");
    passes(line, adapter);
  }
});

test("S4-5: links inside text fail in Apps; a link button style and a subscripted call pass", () => {
  const texts = [
    "let text = try AttributedString(markdown: source)",
    "let text = try AttributedString( markdown: source, options: options)",
    "attributes[NSAttributedString.Key.link] = url",
    "container.link = url",
    "attributes[.link] = url",
    "attributes[ .link ] = url",
    'Text("Read [the help](https://example.com)")',
    'Text("Open [today](obsidian://daily?vault=v)")',
    'Text("[x](omnifocus:///add?name=y)")',
    // PR #73 round 1: a dictionary literal, an added attribute, a container, angle brackets,
    // an autolink, an explicit `.init`.
    'NSAttributedString(string: "x", attributes: [.link: url])',
    "let attributes: [NSAttributedString.Key: Any] = [.font: font, .link: url]",
    "text.addAttribute(.link, value: url, range: range)",
    "let container = AttributeContainer().link(url)",
    'Text("Read [the help](<https://example.com>)")',
    'Text("Read <https://example.com>")',
    "Text(try AttributedString.init(markdown: source))",
  ];
  for (const line of texts) {
    fails(line, app, "URL opener");
    passes(line, adapter);
  }
  for (const line of [
    ".buttonStyle(.link)",
    'Button("Open quarter note") { show(note) }.buttonStyle(.link)',
    "if style.link == other.link { return }",
    "let value = handlers[0](value: 1)",
    "let link = row.link",
    "func sorted<T: Comparable>(_ items: [T]) -> [T] { items }",
    "switch kind { case .link: break }",
  ]) {
    passes(line, app);
  }
});

test("S4-5: wrapped link attributes fail in Apps, in swift-format's shape (PR #73 round 2)", () => {
  const wrapped = [
    'let attributes: [NSAttributedString.Key: Any] = [\n  .link: URL(string: "omnifocus:///add?name=x")!\n]',
    "let attributes: [NSAttributedString.Key: Any] = [\n  .font: font,\n  .link: url,\n]",
    "text.addAttribute(\n  .link, value: url, range: range)",
    "text.addAttribute(\n  .link,\n  value: url,\n  range: range\n)",
  ];
  for (const text of wrapped) {
    const inApp = check({ [app]: `import Foundation\n${text}\n` });
    assert.equal(inApp.status, 1, `${text}\n${inApp.stdout}`);
    assert.match(inApp.stdout, /A\.swift:\d+: URL opener/, text);
    const inAdapter = check({ [adapter]: `import Foundation\n${text}\n` });
    assert.equal(inAdapter.status, 0, `${text}\n${inAdapter.stdout}`);
  }
  for (const text of [
    ".buttonStyle(.link)",
    "Button(action: open) {\n  Text(title)\n}\n.buttonStyle(.link)",
    "switch kind {\ncase .link: break\ndefault: break\n}",
    "text.addAttribute(\n  .font, value: font, range: range)",
  ]) {
    const result = check({ [app]: `import Foundation\n${text}\n` });
    assert.equal(result.status, 0, `${text}\n${result.stdout}`);
  }
});

test("S4-5: the opener's three texts pass once in its own file, never twice or elsewhere", () => {
  const opener = "Apps/Mac/Sources/Links/LinkOpener.swift";
  const texts = [
    "    NSWorkspace.shared.open(url)",
    "      .environment(\\.openURL, OpenURLAction { opener.openFromText($0) })",
    "  func openFromText(_ url: URL) -> OpenURLAction.Result {",
  ];
  for (const line of texts) {
    passes(line, opener);
    fails(line.trim(), app, "");
    fails(line.trim(), signals, "");
    const twice = check({ [opener]: `import AppKit\n${line}\n${line}\n` });
    assert.equal(twice.status, 1, twice.stdout);
    assert.match(twice.stdout, /LinkOpener\.swift: allowed text more than once/);
  }
  // Only the exact text: another URL call or another action in the opener still fails.
  fails("NSWorkspace.shared.open(other)", opener, "process or script");
  fails("NSWorkspace.shared.open(url, configuration: c)", opener, "process or script");
  fails(".environment(\\.openURL, OpenURLAction { _ in .systemAction })", opener, "URL opener");
  fails("@Environment(\\.openURL) private var openURL", opener, "URL opener");
});

test("U-12: the opener's one Finder reveal passes once in its own file, never twice or elsewhere", () => {
  const opener = "Apps/Mac/Sources/Links/LinkOpener.swift";
  const line = "    NSWorkspace.shared.activateFileViewerSelecting(urls)";
  passes(line, opener);
  fails(line.trim(), app, "process or script");
  fails(line.trim(), signals, "process or script");
  const twice = check({ [opener]: `import AppKit\n${line}\n${line}\n` });
  assert.equal(twice.status, 1, twice.stdout);
  assert.match(twice.stdout, /LinkOpener\.swift: allowed text more than once/);
  // Only the exact text: another selection or another Finder call in the opener still fails.
  fails("NSWorkspace.shared.activateFileViewerSelecting(others)", opener, "process or script");
  fails("NSWorkspace.shared.selectFile(path, inFileViewerRootedAtPath: root)", opener, "process or script");
  // It changes no app's run state: the `activate` member rule does not take it.
  const result = check({ [opener]: `import AppKit\n${line}\n` });
  assert.doesNotMatch(result.stdout, /app run state/);
});

test("S4-5: both scenes of the app route their links through the opener", () => {
  const appFile = "Apps/Mac/Sources/MoonShineApp.swift";
  const both = [
    "WindowGroup {",
    "  RootView(model: model)",
    "    .linksThroughOpener(model)",
    "    .task { model.start() }",
    "}",
    "Settings {",
    "  SettingsView(model: model)",
    "    .linksThroughOpener(model)",
    "}",
  ].join("\n");
  const clean = check({ [appFile]: `import SwiftUI\n${both}\n` });
  assert.equal(clean.status, 0, clean.stdout + clean.stderr);
  // A call in a comment does not count (PR #73 round 1).
  const commented = [
    "// RootView(model: model).linksThroughOpener(model)",
    "/* SettingsView(model: model).linksThroughOpener(model) */",
    "WindowGroup { RootView(model: model) }",
    "Settings { SettingsView(model: model) }",
  ].join("\n");
  const inComments = check({ [appFile]: `import SwiftUI\n${commented}\n` });
  assert.equal(inComments.status, 1, inComments.stdout);
  assert.match(inComments.stdout, /RootView without the opener/);
  assert.match(inComments.stdout, /SettingsView without the opener/);
  // Nested comments, a conditional scene and a call outside its scene's body do not count
  // (PR #73 round 2).
  const nested = [
    "WindowGroup {",
    "  /* a /* b */ RootView(model: model).linksThroughOpener(model) */",
    "  RootView(model: model)",
    "}",
    "Settings {",
    "  SettingsView(model: model)",
    "    .linksThroughOpener(model)",
    "}",
  ].join("\n");
  const inNested = check({ [appFile]: `import SwiftUI\n${nested}\n` });
  assert.equal(inNested.status, 1, inNested.stdout);
  assert.match(inNested.stdout, /MoonShineApp\.swift: RootView without the opener/);
  assert.doesNotMatch(inNested.stdout, /SettingsView without the opener/);
  const conditional = [
    "WindowGroup {",
    "  RootView(model: model)",
    "    .linksThroughOpener(model)",
    "}",
    "Settings {",
    "  #if DEBUG",
    "    SettingsView(model: model).linksThroughOpener(model)",
    "  #else",
    "    SettingsView(model: model)",
    "  #endif",
    "}",
  ].join("\n");
  const inConditional = check({ [appFile]: `import SwiftUI\n${conditional}\n` });
  assert.equal(inConditional.status, 1, inConditional.stdout);
  assert.match(inConditional.stdout, /MoonShineApp\.swift: conditional compilation in the scene file/);
  const outside = [
    "let preview = RootView(model: model).linksThroughOpener(model)",
    "WindowGroup { RootView(model: model) }",
    "Settings { SettingsView(model: model).linksThroughOpener(model) }",
  ].join("\n");
  const inOutside = check({ [appFile]: `import SwiftUI\n${outside}\n` });
  assert.equal(inOutside.status, 1, inOutside.stdout);
  assert.match(inOutside.stdout, /MoonShineApp\.swift: RootView without the opener/);
  for (const [scene, without] of [
    ["RootView", both.replace("  RootView(model: model)\n    .linksThroughOpener(model)", "  RootView(model: model)")],
    ["SettingsView", both.replace("  SettingsView(model: model)\n    .linksThroughOpener(model)", "  SettingsView(model: model)")],
  ]) {
    const result = check({ [appFile]: `import SwiftUI\n${without}\n` });
    assert.equal(result.status, 1, `${scene}\n${result.stdout}`);
    assert.match(result.stdout, new RegExp(`MoonShineApp\\.swift: ${scene} without the opener`));
  }
});

const eventStore = "Adapters/Sources/CalendarAdapter/SystemEventStore.swift";
const calendarFile = "Adapters/Sources/CalendarAdapter/Provider.swift";

test("EventKit is imported only by the event store, in any spelling", () => {
  const spellings = [
    "import EventKit",
    "@preconcurrency import EventKit",
    "public import EventKit",
    "@_spi(X) internal import EventKit",
    "import class EventKit.EKEventStore",
    "import /* read only */ EventKit",
    "/* read only */ import EventKit",
    "import `EventKit`",
    "let x = 1; import EventKit",
  ];
  for (const where of [calendarFile, adapter, app, "MoonShineCore/Sources/MoonShineCore/A.swift"]) {
    for (const spelling of spellings) fails(spelling, where, "EventKit import");
  }
  for (const spelling of spellings) passes(spelling, eventStore);
  passes("import EventKitty");
  passes("// import EventKit");
  passes("let x = 1 // import EventKit");
});

test("EventKitUI is imported nowhere, the event store included", () => {
  for (const where of [eventStore, calendarFile, app]) {
    for (const spelling of ["import EventKitUI", "@preconcurrency import EventKitUI", "/* ui */ import EventKitUI"]) {
      fails(spelling, where, "EventKitUI import");
    }
  }
});

test("no other file names an EventKit type", () => {
  for (const where of [calendarFile, app, adapter]) {
    for (const line of ["let store: EKEventStore", "let view = EKEventEditViewController()", "_ = EKEvent.self"]) {
      fails(line, where, "EventKit name");
    }
  }
  passes("let store = EKEventStore()", eventStore);
  passes("/// Wraps EKEventStore.", calendarFile);
  passes("let speaker = SPEAKer()", calendarFile);
});

test("the test folders are searched for EventKit imports and names, not for vault writes", () => {
  const tests = [
    "Adapters/Tests/CalendarAdapterTests/LiveTests.swift",
    "MoonShineCore/Tests/MoonShineCoreTests/A.swift",
    "Apps/MoonShineMac/MoonShineMacTests/A.swift",
    "Apps/MoonShineMacTests/A.swift",
  ];
  for (const where of tests) {
    fails("import EventKit", where, "EventKit import");
    fails("import EventKitUI", where, "EventKitUI import");
    fails("let store = EKEventStore()", where, "EventKit name");
    passes("try FileManager.default.removeItem(at: url)", where);
    passes("try store.save(event)", where);
  }
});

test("S4-3d: an app test reaches no live calendar store; the adapter's own tests and the app may", () => {
  const appTests = ["Apps/Mac/Tests/A.swift", "Apps/MoonShineMacTests/A.swift"];
  for (const where of appTests) {
    for (const line of [
      "import CalendarAdapter",
      "@testable import CalendarAdapter",
      "@preconcurrency import CalendarAdapter",
      "let provider = EventKitCalendarProvider()",
      "let store = SystemEventStore()",
      "_ = CalendarAdapter.EventKitCalendarProvider.self",
    ]) {
      fails(line, where, "live calendar in an app test");
    }
    passes("let provider = FakeCalendar()", where);
    passes("// EventKitCalendarProvider is built only in AppModel.production()", where);
  }
  passes("import CalendarAdapter", "Apps/Mac/Sources/AppModel.swift");
  passes("let live = EventKitCalendarProvider()", "Apps/Mac/Sources/AppModel.swift");
  passes("@testable import CalendarAdapter", "Adapters/Tests/CalendarAdapterTests/A.swift");
  passes("let provider = EventKitCalendarProvider(store: fake)", "Adapters/Tests/CalendarAdapterTests/A.swift");
});

test("the event store calls no EventKit write and asks for no reminders", () => {
  for (const line of [
    "try store.save(event, span: .thisEvent)",
    "try store.remove(event, span: .thisEvent, commit: true)",
    "try store.commit()",
    "try store.saveCalendar(calendar, commit: true)",
    "try store.removeCalendar(calendar, commit: true)",
    "try store.saveReminder(reminder, commit: true)",
    "try store.removeReminder(reminder, commit: true)",
    "try await store.requestWriteOnlyAccessToEvents()",
    "try await store.requestFullAccessToReminders()",
    "store.requestAccess(to: .event) { _, _ in }",
    "try save(event, span: .thisEvent)",
    "// store.save(event, span: .thisEvent)",
  ]) {
    fails(line, eventStore, "calendar write");
  }
  for (const line of [
    "try await store.requestFullAccessToEvents()",
    "store.reset()",
    "func remove(_ x: Int) {}",
    "let saved = store.calendars(for: .event)",
  ]) {
    passes(line, eventStore);
  }
  // Elsewhere these names are free: `Array.remove` is not a calendar write.
  passes("items.remove(at: 0)", calendarFile);
  passes("try context.save()", calendarFile);
});

test("a missing required folder exits 2", () => {
  for (const folders of [["MoonShineCore/Sources"], ["Adapters/Sources"], []]) {
    const result = check({}, folders);
    assert.equal(result.status, 2, result.stdout + result.stderr);
    assert.match(result.stderr, /not a folder/);
  }
});

test("the repository is clean, and not by accident", () => {
  const result = run(repository);
  assert.equal(result.status, 0, result.stdout + result.stderr);
  // Without the allowlist the same texts fail: the search does see them.
  for (const [path, text] of [
    [store, "DatabasePool(path: path)"],
    [tool, "FileHandle.standardError.write("],
    [bridge, "let process = Process()"],
    [bridge, "process.terminate()"],
    [bridge, "kill(process.processIdentifier, SIGKILL)"],
    [mapping, "open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)"],
    [boundedFile, "open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)"],
  ]) {
    fails(text, path.replace(".swift", "Copy.swift"));
  }
});
