import Foundation
import MoonShineCore
import Testing

@testable import MoonShineMac

/// What Horizons may say (`design/copy.md` § Horizons; HZ-2): the app's own words count nothing
/// but years, and never say that something is missing. The owner's names, phrases and titles
/// are left out: they are his, shown as written.
@Suite(.serialized) struct HorizonsWordsTests {
  /// Never here, in any language (`copy.md:829`), and no word of the app's that counts.
  static let banned = [
    "no goal", "not linked", "leads nowhere", "vision", "mission", "life goal", "goals",
    "без цели", "не связано", "никуда не ведёт", "миссия", "цель жизни", "целей",
  ]

  /// The app's words on a page: the rungs' names and words, the subtitle, the heads, the words
  /// of `in focus` and of a goal of another row, and VoiceOver's labels.
  static func appWords(_ screen: HorizonsScreen) -> [String] {
    var words = screen.rungs.flatMap { [$0.name, $0.words].compactMap { $0 } }
    words += [screen.subtitle, screen.yearHead, screen.quarterHead].compactMap { $0 }
    for line in screen.lines {
      for cell in [line.year, line.quarter].compactMap({ $0 }) {
        if case .inFocus = cell.item { words.append(cell.text) }
        if case .elsewhere = cell.item, cell.text == "•" { words.append(cell.text) }
        if let label = cell.custom?.label { words.append(label) }
      }
    }
    return words
  }

  /// Years, `Q4`, and the number of a distance or a length; nothing else with a digit.
  static func withoutYears(_ text: String) -> String {
    text.replacing(/\b(19|20|21)\d\d\b/, with: "").replacing(/\bQ[1-4]\b/, with: "")
      .replacing(/\b\d{1,3} (year|years|год|года|лет)\b/, with: "")
  }

  @MainActor @Test func theAppCountsNothingButYears() async throws {
    let demo = try await demoOverview()
    let stress = HorizonsStress.overview
    let small = HorizonsSmall()
    for locale in [HorizonsWorld.en, HorizonsWorld.ru] {
      let screens = [
        small.screen(locale),
        HorizonsScreen(
          demo, page: demo.horizons(of: demo.defaultHorizonsQuarter), locale: locale),
        HorizonsScreen(
          stress, page: stress.horizons(of: HorizonsStress.quarter), locale: locale),
      ]
      for screen in screens {
        let words = Self.appWords(screen)
        #expect(words.count > 5)
        for text in words {
          #expect(Self.withoutYears(text).allSatisfy { !$0.isNumber }, "\(text)")
          for banned in Self.banned {
            #expect(!text.lowercased().contains(banned), "\(text)")
          }
        }
      }
      let empty = String(HorizonsScreen.emptyText(locale: locale).characters).lowercased()
      for banned in Self.banned { #expect(!empty.contains(banned)) }
    }
  }
}

/// No log, no trap and no red or amber in Horizons' sources (`horizons.md` § Words, CLAUDE.md
/// rule 8; HZ-2): a phrase must never reach a log or an error. Read from the app's own tracked
/// sources, without regard to case.
@Suite struct HorizonsSourcesTests {
  /// Matched against the lowercased text.
  static var forbidden: [Regex<Substring>] {
    [
      /\bprint\(/, /debugprint\(/, /\bdump\(/, /logger/, /os_log/, /nslog/, /fatalerror\(/,
      /precondition\(/, /\bassert\(/, /assertionfailure\(/, /\.red\b/, /\.orange\b/, /\.pink\b/,
      /systemred/, /systemorange/, /color\(red:/, /duetext/, /duefill/,
    ]
  }

  static func isForbidden(_ text: String) -> Bool {
    let lowered = text.lowercased()
    return forbidden.contains { lowered.contains($0) }
  }

  static func files() throws -> [URL] {
    let folder = SystemSymbolTests.sources.appending(path: "Horizons", directoryHint: .isDirectory)
    return try FileManager.default.contentsOfDirectory(
      at: folder, includingPropertiesForKeys: nil
    ).filter { $0.pathExtension == "swift" }
  }

  @Test func horizonsLogsNothingAndShowsNoRedOrAmber() throws {
    let files = try Self.files()
    #expect(files.count >= 4)
    for file in files {
      #expect(!Self.isForbidden(try readFileText(file)), "\(file.lastPathComponent)")
    }
  }

  /// The page's greys are `Tokens.secondary` and `Tokens.tertiary`, never the system's
  /// (PR #140's pictures).
  @Test func horizonsTakesItsGreysFromTheTokens() throws {
    for file in try Self.files() {
      let text = try readFileText(file)
      #expect(
        !text.contains("(.secondary)") && !text.contains("(.tertiary)"),
        "\(file.lastPathComponent)")
    }
  }

  @Test func theScanFindsWhatItLooksFor() {
    let samples = [
      "print(phrase)", "Logger().info", "fatalError(\"x\")", "Color.red",
      ".foregroundStyle(.orange)", "Tokens.dueText", "NSColor.systemRed", "assert(ok)",
      "debugPrint(x)", "Color(red: 1, green: 0, blue: 0)",
    ]
    for sample in samples { #expect(Self.isForbidden(sample), "\(sample)") }
    for clean in ["page.rungs.reduce(0)", "Redacted", "blueprint(", ".tertiary", "reasons"] {
      #expect(!Self.isForbidden(clean), "\(clean)")
    }
  }
}
