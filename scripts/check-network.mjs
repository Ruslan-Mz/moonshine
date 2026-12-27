#!/usr/bin/env node
// Only the AI adapter reaches the network (ADR-0005; LT3b). Searches every Swift file under
// `MoonShineCore/`, `Adapters/Sources/`, `Adapters/Tests/` and `Apps/`, tests included, for an
// import of a network framework, a network or web API's name, and a `contentsOf:` initialiser
// (`Data(contentsOf:)`, `String(contentsOf:)`, …), which reads a URL of any scheme, `https`
// included. The AI adapter's two folders, `Adapters/Sources/AIAdapter/` and
// `Adapters/Tests/AIAdapterTests/`, are left out as exact path prefixes: a folder that only looks
// like them (`AIAdapterX/`, `Other/AIAdapter/`) is searched.
//
// Comments and strings are searched too: a name in prose fails, so the check cannot be fooled by
// a misread comment. Only folders named `.build` are skipped; a `DerivedData` inside the searched
// folders is searched. Method calls with `contentsOf:` pass (`handle.write(contentsOf:)`,
// `append(contentsOf:)`): only a type's initialiser (`Data(`, `Data.init(`, `.init(`) fails, its
// argument label on the same line or a later one.
//
// It is a text search over the names listed below: it catches a network call added by accident,
// not one hidden on purpose. What it does not see: `Process` (a child process can reach the
// network; `scripts/check-vault-writes.mjs` rules where one may start); `URL.lines` (`.lines`
// alone would hit the app's own workspace lines); a call through a variable or a function
// reference; anything in a dependency.
//
// A symbolic link under a searched folder is a finding: SwiftPM compiles what it points to, and
// the search does not follow it.
//
// Usage: node scripts/check-network.mjs [repository root]
// Exit 0 clean, 1 with `file:line: pattern` per finding (never the line's text), 2 when a
// required folder is missing.
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative, sep } from "node:path";

const required = ["MoonShineCore", "Adapters/Sources", "Adapters/Tests", "Apps"];
// The AI adapter and its tests: the one place that may reach the network.
const exempt = ["Adapters/Sources/AIAdapter/", "Adapters/Tests/AIAdapterTests/"];

// Every import spelling `scripts/check-core-imports.sh` accepts: block comments before the
// import and before the name, attributes (`@preconcurrency`), access modifiers, a symbol kind
// (`import class WebKit.WKWebView`), backticks.
const importOf = (module) =>
  new RegExp(
    "(^|;)\\s*(/\\*[^*]*\\*/\\s*)*" +
      "((@[A-Za-z_]+(\\s*\\([^)]*\\))?|public|package|internal|fileprivate|private)\\s+)*" +
      "import\\s+(/\\*[^*]*\\*/\\s*)*((typealias|struct|class|enum|protocol|let|var|func)\\s+)?" +
      `(/\\*[^*]*\\*/\\s*)*\`?${module}\`?([^A-Za-z0-9_]|$)`,
  );

// [name, pattern], searched on each line.
const linePatterns = [
  ["Network import", importOf("Network")],
  ["CFNetwork import", importOf("CFNetwork")],
  ["WebKit import", importOf("WebKit")],
  ["NW type", /\bNW[A-Z]\w*/],
  // As substrings: `NSURLSession`, `URLSessionConfiguration`, `NSMutableURLRequest`.
  ["URLSession", /URLSession/],
  ["URLRequest", /URLRequest/],
  ["NSURLConnection", /NSURLConnection/],
  ["NSURLDownload", /NSURLDownload/],
  ["CFStream", /CFStream/],
  ["CFHTTP", /CFHTTP/],
  ["CFSocket", /CFSocket/],
  ["CFHost", /CFHost/],
  ["WKWebView", /WKWebView/],
  ["URL.AsyncBytes", /URL\.AsyncBytes/],
  ["resourceBytes", /\.resourceBytes/],
  ["getaddrinfo", /\bgetaddrinfo\b/],
  ["gethostbyname", /\bgethostbyname\b/],
  ["socket", /\bsocket\s*\(/],
  ["getStreamsToHost", /getStreamsToHost/],
  // `NetService`, `NetServiceBrowser` (PR #132 round 1).
  ["NetService", /\bNetService\w*/],
  // CFNetwork's calls that `import Foundation` brings: `CFNetService…`, `CFNetwork…`.
  ["CFNet", /\bCFNet\w*/],
  // `CFReadStreamCreateWithFTPURL` and the like; `CFStream…` is matched above.
  ["CF stream create", /\bCF(Read|Write)StreamCreate\w*/],
  ["AsyncImage", /\bAsyncImage\b/],
  ["byReferencing", /\bbyReferencing\s*:/],
  ["Host", /\bHost\s*\.\s*(current|init)\b/],
  // Word-bounded: `AddTimeHost(` and `…InATestHost(` pass.
  ["Host", /\bHost\s*\(/],
];

// [name, pattern], searched on the whole file, across line breaks; the finding is on the line
// where the match starts.
const filePatterns = [
  ["contentsOf initialiser", /\b[A-Z]\w*\s*\(\s*contentsOf\s*:/g],
  ["contentsOf initialiser", /\b[A-Z]\w*\.init\s*\(\s*contentsOf\s*:/g],
  ["contentsOf initialiser", /\.init\s*\(\s*contentsOf\s*:/g],
];

/// Swift files under `dir`, and every symbolic link (a finding, never followed).
function walk(dir) {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = join(dir, entry.name);
    const file = relative(root, path).split(sep).join("/");
    if (entry.isSymbolicLink()) return [{ path, file, link: true }];
    if (entry.isDirectory()) {
      const skipped = entry.name === ".build" || exempt.includes(`${file}/`);
      return skipped ? [] : walk(path);
    }
    return entry.isFile() && entry.name.endsWith(".swift") ? [{ path, file }] : [];
  });
}

const root = process.argv[2] ?? ".";
const isFolder = (path) => existsSync(path) && statSync(path).isDirectory();
const missing = required.filter((dir) => !isFolder(join(root, dir)));
if (missing.length > 0) {
  console.error(`check-network: not a folder: ${missing.join(", ")}`);
  process.exit(2);
}

// A set: two patterns of one name on one line are one finding.
const findings = new Set();
for (const dir of required) {
  for (const { path, file, link } of walk(join(root, dir))) {
    if (link) {
      findings.add(`${file}: symbolic link`);
      continue;
    }
    const source = readFileSync(path, "utf8");
    source.split("\n").forEach((line, index) => {
      for (const [name, pattern] of linePatterns) {
        if (pattern.test(line)) findings.add(`${file}:${index + 1}: ${name}`);
      }
    });
    for (const [name, pattern] of filePatterns) {
      for (const match of source.matchAll(pattern)) {
        findings.add(`${file}:${source.slice(0, match.index).split("\n").length}: ${name}`);
      }
    }
  }
}

if (findings.size > 0) {
  console.log("Network access outside the AI adapter (ADR-0005):");
  console.log([...findings].join("\n"));
  process.exit(1);
}
console.log("Network: clean");
