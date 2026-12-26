// Tests for check-network.mjs on throwaway folders: node --test scripts/check-network.test.mjs
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, mkdirSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

const script = join(dirname(fileURLToPath(import.meta.url)), "check-network.mjs");
const repository = dirname(dirname(fileURLToPath(import.meta.url)));
const required = ["MoonShineCore", "Adapters/Sources", "Adapters/Tests", "Apps"];
const adapter = "Adapters/Sources/OmniFocusAdapter/A.swift";
const searched = [
  adapter,
  "MoonShineCore/Sources/MoonShineCore/A.swift",
  "MoonShineCore/Tests/MoonShineCoreTests/A.swift",
  "Adapters/Tests/OmniFocusAdapterTests/A.swift",
  "Apps/Mac/Sources/A.swift",
  "Apps/Mac/Tests/A.swift",
];
const exempt = ["Adapters/Sources/AIAdapter/Client.swift", "Adapters/Tests/AIAdapterTests/ClientTests.swift"];

function run(root) {
  return spawnSync("node", [script, root], { encoding: "utf8" });
}

/// A throwaway repository with the required folders and the given files.
function repositoryWith(files, folders = required) {
  const root = mkdtempSync(join(tmpdir(), "network-"));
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

/// `text` after a first line `import Foundation`; the finding is on `line` (2 by default).
function fails(text, name, where = adapter, line = 2) {
  const result = check({ [where]: `import Foundation\n${text}\n` });
  assert.equal(result.status, 1, `${text}\n${result.stdout}${result.stderr}`);
  assert.match(result.stdout, new RegExp(`^${escape(where)}:${line}: ${escape(name)}$`, "m"), text);
}

function passes(text, where = adapter) {
  const result = check({ [where]: `import Foundation\n${text}\n` });
  assert.equal(result.status, 0, `${text}\n${result.stdout}${result.stderr}`);
  assert.match(result.stdout, /clean/);
}

test("every import spelling of Network, CFNetwork and WebKit fails, in every searched folder", () => {
  const spellings = (module) => [
    `import ${module}`,
    `@preconcurrency import ${module}`,
    `public import ${module}`,
    `@_spi(X) internal import ${module}`,
    `import class ${module}.Thing`,
    `import /* reach */ ${module}`,
    `/* reach */ import ${module}`,
    `import \`${module}\``,
    `let x = 1; import ${module}`,
  ];
  for (const module of ["Network", "CFNetwork", "WebKit"]) {
    for (const where of searched) {
      for (const spelling of spellings(module)) fails(spelling, `${module} import`, where);
    }
  }
  passes("import NetworkKitty");
  passes("import WebKitty");
  passes("import MoonShineCore");
});

test("every network name fails, in code, in a string and in a comment", () => {
  const names = [
    ["let connection = NWConnection(host: host, port: port, using: .tcp)", "NW type"],
    ["var monitor: NWPathMonitor?", "NW type"],
    ["let session = URLSession.shared", "URLSession"],
    ["let configuration = URLSessionConfiguration.default", "URLSession"],
    ["let old = NSURLSession.shared", "URLSession"],
    ["var request = URLRequest(url: url)", "URLRequest"],
    ["let request = NSMutableURLRequest(url: url)", "URLRequest"],
    ["let connection = NSURLConnection(request: r, delegate: nil)", "NSURLConnection"],
    ["let download = NSURLDownload(request: r, delegate: nil)", "NSURLDownload"],
    ["CFStreamCreatePairWithSocketToHost(nil, host, 80, &read, &write)", "CFStream"],
    ["let message = CFHTTPMessageCreateEmpty(nil, true)", "CFHTTP"],
    ["let socket = CFSocketCreate(nil, 0, 0, 0, 0, nil, nil)", "CFSocket"],
    ["let host = CFHostCreateWithName(nil, name)", "CFHost"],
    ["let view = WKWebView(frame: .zero)", "WKWebView"],
    ["let bytes: URL.AsyncBytes", "URL.AsyncBytes"],
    ["for try await byte in url.resourceBytes {}", "resourceBytes"],
    ["getaddrinfo(name, nil, &hints, &result)", "getaddrinfo"],
    ["let entry = gethostbyname(name)", "gethostbyname"],
    ["let fd = socket(AF_INET, SOCK_STREAM, 0)", "socket"],
    ["let fd = Darwin.socket (AF_INET, SOCK_STREAM, 0)", "socket"],
    ["Stream.getStreamsToHost(withName: name, port: 80, inputStream: &i, outputStream: &o)", "getStreamsToHost"],
    ['let service = NetService(domain: "", type: "_x._tcp.", name: "")', "NetService"],
    ["let browser = NetServiceBrowser()", "NetService"],
    ["let service = CFNetServiceCreate(nil, domain, type, name, 0)", "CFNet"],
    ["let settings = CFNetworkCopySystemProxySettings()", "CFNet"],
    ["CFNetworkExecuteProxyAutoConfigurationURL(url, target, callback, &context)", "CFNet"],
    ["let stream = CFReadStreamCreateWithFTPURL(nil, url)", "CF stream create"],
    ["let stream = CFWriteStreamCreateWithFTPURL(nil, url)", "CF stream create"],
    ["AsyncImage(url: url)", "AsyncImage"],
    ["let image = NSImage(byReferencing: url)", "byReferencing"],
    ["let image = NSImage(byReferencing : url)", "byReferencing"],
    ["let names = Host.current().names", "Host"],
    ["let host = Host . init(name: name)", "Host"],
    ['let host = Host(name: "invented.example")', "Host"],
  ];
  for (const [line, name] of names) {
    fails(line, name);
    fails(`let text = "${line.replaceAll('"', "'")}"`, name);
    fails(`/// See ${line}`, name);
  }
});

test("a contentsOf: initialiser fails, also across line breaks, on the line where it starts", () => {
  for (const line of [
    "let data = try Data(contentsOf: url)",
    "let text = try String(contentsOf: url, encoding: .utf8)",
    "let data = try Data (contentsOf : url)",
    "let data = NSData(contentsOf: url)",
    "let dictionary = NSDictionary(contentsOf: url)",
    "let data = try Data.init(contentsOf: url)",
    "let data: Data = try .init(contentsOf: url)",
    "// try Data(contentsOf: url)",
  ]) {
    fails(line, "contentsOf initialiser");
  }
  for (const text of [
    "let data = try Data(\n  contentsOf: url)",
    "let data = try Data(\n  contentsOf:\n  url)",
    "let text = try String(\n  contentsOf: url,\n  encoding: .utf8\n)",
    "let data = try Data.init(\n  contentsOf: url)",
    "let data: Data = try .init(\n  contentsOf: url)",
  ]) {
    fails(text, "contentsOf initialiser");
  }
});

test("look-alike names and methods with contentsOf: pass", () => {
  passes(
    [
      "AddTimeHost(model: model)",
      "func runsInATestHost() -> Bool { false }",
      "let inHost = runsInATestHost()",
      "try handle.write(contentsOf: Data(text.utf8))",
      "items.append(contentsOf: more)",
      "let total = lines.count",
      "let process = Process()",
      "let request = makeRequest()",
      "let host = hostName",
    ].join("\n"),
  );
});

test("the two AI adapter folders are exempt, exactly", () => {
  const text = "import Network\nlet session = URLSession.shared\nlet data = try Data(contentsOf: url)\n";
  for (const where of exempt) {
    const result = check({ [where]: text });
    assert.equal(result.status, 0, `${where}\n${result.stdout}${result.stderr}`);
  }
  for (const where of [
    "Adapters/Sources/AIAdapterX/A.swift",
    "Adapters/Sources/Other/AIAdapter/A.swift",
    "Adapters/Tests/AIAdapterTestsX/A.swift",
    "Adapters/Tests/AIAdapter/A.swift",
    "Apps/Mac/Sources/AIAdapter/A.swift",
    "MoonShineCore/Sources/AIAdapter/A.swift",
  ]) {
    fails("let session = URLSession.shared", "URLSession", where);
  }
});

test("only build folders are skipped: a nested DerivedData is searched; other files are not", () => {
  fails("let session = URLSession.shared", "URLSession", "Apps/Mac/Sources/DerivedData/A.swift");
  fails("let session = URLSession.shared", "URLSession", "MoonShineCore/Package.swift");
  const result = check({
    "Adapters/Sources/.build/checkouts/B.swift": "let session = URLSession.shared\n",
    "Apps/Mac/.build/B.swift": "let session = URLSession.shared\n",
    "Adapters/Sources/OmniFocusAdapter/notes.md": "let session = URLSession.shared\n",
    "DerivedData/B.swift": "let session = URLSession.shared\n",
  });
  assert.equal(result.status, 0, result.stdout + result.stderr);
  assert.match(result.stdout, /clean/);
});

test("a symbolic link under a searched folder is a finding, file or folder", () => {
  for (const [target, link] of [
    ["Elsewhere/B.swift", "Adapters/Sources/ObsidianAdapter/B.swift"],
    ["Elsewhere", "MoonShineCore/Sources/Linked"],
    ["Elsewhere/B.swift", "Adapters/Tests/ObsidianAdapterTests/B.swift"],
    ["Elsewhere/B.swift", "Apps/Mac/B.swift"],
  ]) {
    const root = repositoryWith({ "Elsewhere/B.swift": "let x = 1\n" });
    mkdirSync(dirname(join(root, link)), { recursive: true });
    symlinkSync(join(root, target), join(root, link));
    const result = run(root);
    assert.equal(result.status, 1, `${link}\n${result.stdout}${result.stderr}`);
    assert.match(result.stdout, new RegExp(`^${escape(link)}: symbolic link$`, "m"));
  }
});

test("a missing required folder exits 2", () => {
  for (const folder of required) {
    const result = check({}, required.filter((other) => other !== folder));
    assert.equal(result.status, 2, `${folder}\n${result.stdout}${result.stderr}`);
    assert.match(result.stderr, /not a folder/);
  }
  assert.equal(check({}).status, 0);
});

test("a finding prints no text from its line", () => {
  const text = [
    "let zebraSecret = URLSession.shared",
    "let quokkaSecret = try Data(",
    "  contentsOf: walrusSecret)",
    "import /* yakSecret */ Network",
  ].join("\n");
  const result = check({ [adapter]: `${text}\n` });
  assert.equal(result.status, 1, result.stdout + result.stderr);
  assert.match(result.stdout, /A\.swift:1: URLSession/);
  assert.match(result.stdout, /A\.swift:2: contentsOf initialiser/);
  assert.match(result.stdout, /A\.swift:4: Network import/);
  for (const secret of ["zebra", "quokka", "walrus", "yak", "shared", "contentsOf:"]) {
    assert.doesNotMatch(result.stdout + result.stderr, new RegExp(secret), secret);
  }
});

test("the real repository is clean", () => {
  const result = run(repository);
  assert.equal(result.status, 0, result.stdout + result.stderr);
});
