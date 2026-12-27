import Foundation

/// Reads a local file through FileManager: the `contentsOf:` initialisers also read remote URLs, which only
/// the AI adapter may reach (`scripts/check-network.mjs`, LT3b).
func readFile(_ url: URL) throws -> Data {
  guard let data = FileManager.default.contents(atPath: url.path(percentEncoded: false)) else {
    throw CocoaError(.fileReadNoSuchFile)
  }
  return data
}

func readFileText(_ url: URL) throws -> String {
  String(decoding: try readFile(url), as: UTF8.self)
}
