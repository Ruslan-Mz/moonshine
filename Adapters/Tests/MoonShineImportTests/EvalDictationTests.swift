import AIAdapter
import AssistantKeychain
import Foundation
import MoonShineCore
import Synchronization
import Testing

@testable import moonshine_import

#if os(macOS)

  /// `moonshine-import eval-dictation` (plan LT3c § 4) against fakes: no test reaches the network,
  /// the Keychain or a terminal. Every text, name, key and reply here is invented.
  @Suite struct EvalDictationTests {
    static let ordinary = "С 19:00 до 20:30 играл на фортепиано."
    static let long = "From 18:00 to 19:10 I practised Spanish."

    static let set: Data = {
      let row1: [String: Any] = [
        "kind": "activity", "day": "2027-03-10", "start": "19:00", "end": "20:30",
        "subject": "line:piano",
      ]
      let row2: [String: Any] = [
        "kind": "activity", "day": "2027-03-10", "start": "18:00", "end": "19:10",
        "subject": "line:spanish",
      ]
      let cases: [[String: Any]] = [
        [
          "id": "ru-01", "language": "ru", "text": ordinary, "now": "2027-03-10 22:40",
          "zone": "Europe/Moscow", "rows": [row1],
        ],
        [
          "id": "en-01", "language": "en", "text": long, "now": "2027-03-10 22:00",
          "zone": "Europe/London", "long": true, "rows": [row2],
        ],
        [
          "id": "ru-02", "language": "ru", "text": "Гаммы 20 минут.", "now": "2027-03-10 22:00",
          "zone": "Europe/Moscow", "after": "LT3d",
          "rows": [
            [
              "kind": "activity", "day": "2027-03-10", "minutes": 20, "subject": "line:piano",
            ]
          ],
        ],
      ]
      let set: [String: Any] = [
        "lines": [["key": "piano", "name": "Фортепиано"], ["key": "spanish", "name": "Spanish"]],
        "categories": ["sleep": "Sleep"], "cases": cases,
      ]
      return try! JSONSerialization.data(withJSONObject: set)
    }()

    static let pianoReply = AIReply(
      text: Data(
        (#"{"items":[{"kind":"activity","name":"играл на фортепиано","then":null,"part":null,"#
          + #""start":{"span":"С 19:00","value":"19:00"},"end":{"span":"до 20:30","value":"20:30"},"#
          + #""duration":null,"candidates":["piano"]}],"day":null}"#).utf8),
      inputTokens: 1_000, outputTokens: 2_000)
    static let spanishReply = AIReply(
      text: Data(
        (#"{"items":[{"kind":"activity","name":"practised Spanish","then":null,"part":null,"#
          + #""start":{"span":"From 18:00","value":"18:00"},"end":{"span":"to 19:10","value":"19:10"},"#
          + #""duration":null,"candidates":["spanish"]}],"day":null}"#).utf8),
      inputTokens: 1_000, outputTokens: 3_000)

    /// The lines the command printed.
    final class Printed: Sendable {
      let lines = Mutex<[String]>([])
    }

    /// Answers by a word of the case's text, and notes how many lines were printed before the
    /// first call.
    final class FakeProvider: AIProvider, Sendable {
      let answers: [String: Result<AIReply, AIFailure>]
      let sends = Mutex(0)
      let linesBeforeFirstSend = Mutex<Int?>(nil)
      let printed: Printed

      init(_ answers: [String: Result<AIReply, AIFailure>], printed: Printed) {
        self.answers = answers
        self.printed = printed
      }

      func send(_ request: AIRequest) async -> Result<AIReply, AIFailure> {
        let count = printed.lines.withLock { $0.count }
        linesBeforeFirstSend.withLock { if $0 == nil { $0 = count } }
        sends.withLock { $0 += 1 }
        for (word, answer) in answers where request.user.contains(word) { return answer }
        return .failure(.other)
      }
    }

    struct Run {
      let code: Int32
      let output: [String]
      let keyReads: Int
      let sends: Int
      let linesBeforeFirstSend: Int?
      var text: String { output.joined(separator: "\n") }
    }

    static func run(
      _ arguments: [String], terminal: Bool = true, answer: String? = "yes",
      key: KeyRead = .found(AssistantKey("sk-invented-0001")),
      setup: ClaudeSetupProblem? = nil,
      answers: [String: Result<AIReply, AIFailure>] = [
        // Words of the texts only: a line's name stands in every request.
        "фортепиано": .success(pianoReply), "practised": .success(spanishReply),
      ],
      seconds: [Double] = [12, 70],
      set: Data? = set, ownSet: Bool = true
    ) async -> Run {
      let printed = Printed()
      let provider = FakeProvider(answers, printed: printed)
      let keyReads = Mutex(0)
      let times = Mutex(seconds)
      let code = await EvalDictation.run(
        arguments: arguments, set: set, ownSet: ownSet,
        readKey: {
          keyReads.withLock { $0 += 1 }
          return key
        },
        makeProvider: { _, _ in
          if let setup { return .failure(setup) }
          return .success(provider)
        },
        startTimer: {
          {
            let next = times.withLock { $0.isEmpty ? 0 : $0.removeFirst() }
            return .milliseconds(Int(next * 1000))
          }
        },
        io: EvalDictation.IO(
          isTerminal: { terminal }, readLine: { answer },
          print: { line in printed.lines.withLock { $0.append(line) } }))
      return Run(
        code: code, output: printed.lines.withLock { $0 }, keyReads: keyReads.withLock { $0 },
        sends: provider.sends.withLock { $0 },
        linesBeforeFirstSend: provider.linesBeforeFirstSend.withLock { $0 })
    }

    static let base = ["--provider", "claude", "--model", "claude-opus-5-5"]

    // MARK: Arguments

    @Test func theOptionsAreRead() {
      #expect(
        EvalDictation.options(
          Self.base + ["--effort", "high", "--runs", "3", "--run", "--details"])
          == EvalDictation.Options(
            model: "claude-opus-5-5", effort: .high, runs: 3, run: true, details: true))
      #expect(
        EvalDictation.options(Self.base)
          == EvalDictation.Options(
            model: "claude-opus-5-5", effort: .low, runs: 1, run: false, details: false))
    }

    static let refused: [[String]] = {
      let tails: [[String]] = [
        ["--runs", "0"], ["--runs", "11"], ["--runs", "x"], ["--runs", "+3"], ["--runs", "03"],
        ["--runs", "٣"], ["--run", "--run"], ["--details", "--details"],
        ["--effort", "max"], ["--verbose"], ["--model", "claude-haiku-5-5"],
      ]
      let others: [[String]] = [
        ["--model", "claude-opus-5-5"], ["--provider", "other", "--model", "claude-opus-5-5"],
        ["--provider", "claude"],
      ]
      return tails.map { base + $0 } + others
    }()

    @Test(arguments: EvalDictationTests.refused)
    func everyOtherArgumentListIsRefused(arguments: [String]) async {
      #expect(EvalDictation.options(arguments) == nil)
      let run = await Self.run(arguments)
      #expect(run.code == 2)
      #expect(run.keyReads == 0 && run.sends == 0)
    }

    @Test func aBadModelIsRefusedBeforeTheKeyIsRead() async {
      let run = await Self.run(["--provider", "claude", "--model", "Claude_Opus", "--run"])
      #expect(run.code == 2)
      #expect(run.keyReads == 0 && run.sends == 0)
    }

    @Test func aMissingOrBadSetSendsNothing() async {
      let missing = await Self.run(Self.base + ["--run"], set: nil)
      #expect(missing.code == 1)
      #expect(missing.text.contains("set: not found"))
      let bad = await Self.run(Self.base + ["--run"], set: Data("{}".utf8))
      #expect(bad.code == 1)
      #expect(bad.text.contains("set: notJSON"))
      #expect(missing.keyReads + bad.keyReads == 0)
    }

    // MARK: The estimate

    /// The input bound: each scored case's request in UTF-8 bytes, which no token count exceeds,
    /// and the framing per call; derived here from the requests, not taken from the command.
    static func inputBound(runs: Int = 1) throws -> Int {
      let set = try DictationSet.decode(Self.set).get()
      let bytes = try set.cases.filter { $0.after == nil }.map { item in
        let (request, _) = try DictationEval.request(item, in: set, effort: .low).get()
        return request.system.utf8.count + request.user.utf8.count + request.schema.utf8.count
          + EvalDictation.framingTokens
      }
      return bytes.reduce(0, +) * runs
    }

    @Test func withoutRunItPrintsTheEstimateAndReadsNoKey() async throws {
      let run = await Self.run(Self.base)
      #expect(run.code == 0)
      #expect(run.keyReads == 0 && run.sends == 0)
      #expect(run.text.contains("cases: 2 scored, 1 skipped"))
      // 2 calls, as the live runs measured (lt3c-run1, lt3c-choice): input about 2 × 1,740 within
      // the bound, output about 2 × 160 at low; at most 2 × 16,000.
      let bound = try Self.inputBound()
      #expect(
        run.text.contains(
          "estimate for 2 calls at low: input about \(min(3_480, bound)) tokens, "
            + "at most \(bound) tokens; output about 320 tokens, at most 32000 tokens"))
      #expect(run.text.contains("cost: about $"))
      #expect(run.text.contains("; at worst $"))
    }

    @Test func theCostIsPerMillionTokens() {
      // 1,500 × $4 + 2,600 × $20 per million.
      #expect(abs(EvalDictation.cost(input: 1_500, output: 2_600, (4, 20)) - 0.058) < 1e-9)
    }

    @Test func theEstimateDependsOnTheEffortAndTheRuns() async throws {
      let high = await Self.run(Self.base + ["--effort", "high"])
      #expect(high.text.contains("output about 800 tokens"))  // 2 × 400, the run at high
      let medium = await Self.run(Self.base + ["--effort", "medium"])
      #expect(medium.text.contains("output about 800 tokens"))  // no run: high's, which bounds it
      let three = await Self.run(Self.base + ["--runs", "3"])
      let bound = try Self.inputBound(runs: 3)
      #expect(
        three.text.contains(
          "estimate for 6 calls at low: input about \(min(10_440, bound)) tokens, "
            + "at most \(bound) tokens; output about 960 tokens, at most 96000 tokens"))
      let unpriced = await Self.run(["--provider", "claude", "--model", "model-without-price"])
      #expect(unpriced.text.contains("cost: n/a"))
      #expect(unpriced.text.contains("at most 32000 tokens"))
    }

    /// An unpriced model still has its bound in tokens before anything is sent (critic 1).
    @Test func anUnpricedModelPrintsItsTokenBoundBeforeTheCalls() async throws {
      let run = await Self.run(["--provider", "claude", "--model", "model-without-price", "--run"])
      #expect(run.code == 0)
      let before = try #require(run.linesBeforeFirstSend)
      let printed = run.output.prefix(before).joined(separator: "\n")
      #expect(printed.contains("at most 32000 tokens"))
      #expect(printed.contains("cost: n/a"))
      #expect(printed.contains("Type yes"))
    }

    // MARK: --run

    @Test func runNeedsTheOwnersTerminal() async {
      let run = await Self.run(Self.base + ["--run"], terminal: false)
      #expect(run.code == 2)
      #expect(run.keyReads == 0 && run.sends == 0)
      #expect(run.text.contains("needs your own terminal"))
    }

    @Test func anythingButYesSendsNothing() async {
      for answer in ["no", "", "y", "YES please", nil] as [String?] {
        let run = await Self.run(Self.base + ["--run"], answer: answer)
        #expect(run.code == 1)
        #expect(run.keyReads == 0 && run.sends == 0)
      }
    }

    @Test func theEstimateComesBeforeTheFirstCall() async throws {
      let run = await Self.run(Self.base + ["--run"])
      #expect(run.code == 0)
      #expect(run.sends == 2)
      let before = try #require(run.linesBeforeFirstSend)
      let printed = run.output.prefix(before).joined(separator: "\n")
      #expect(printed.contains("at most 32000 tokens"))
      #expect(printed.contains("cost: about $"))
      #expect(printed.contains("Type yes"))
    }

    @Test func noKeyOrAKeyOfTheWrongShapeSendsNothing() async {
      let none = await Self.run(Self.base + ["--run"], key: .absent)
      #expect(none.code == 1)
      #expect(none.text.contains("key: none"))
      let denied = await Self.run(Self.base + ["--run"], key: .failed(.denied))
      #expect(denied.text.contains("key: denied"))
      let shape = await Self.run(Self.base + ["--run"], setup: .key)
      #expect(shape.code == 1)
      #expect(shape.text.contains("key: wrong shape"))
      #expect(none.sends + denied.sends + shape.sends == 0)
    }

    @Test func aRunPrintsItsScoreCostAndTimes() async {
      let run = await Self.run(Self.base + ["--run"])
      #expect(run.text.contains("passed 2 / scored 2 · skipped 1"))
      // 2,000 input tokens at $4 and 5,000 output tokens at $20 per million.
      #expect(run.text.contains("tokens: 2000 in, 5000 out"))
      #expect(run.text.contains("cost of calls with a reply: $0.11"))
      #expect(run.text.contains("calls with no usage reported: 0"))
      #expect(run.text.contains("ordinary calls with a reply: median 12.0 s, slowest 12.0 s"))
      #expect(run.text.contains("ordinary calls over 60 s: none"))
      #expect(run.text.contains("long en-01: 70.0 s"))
      #expect(run.text.contains("failed calls: none"))
    }

    /// Every run is sent and printed, with what was spent so far after each, then all runs added
    /// up (review round 1: `--runs` was tested only without `--run`).
    @Test func severalRunsAreEachSentAndAddedUp() async {
      let run = await Self.run(Self.base + ["--runs", "3", "--run"])
      #expect(run.code == 0)
      #expect(run.sends == 6)
      for header in ["run 1:", "run 2:", "run 3:", "all runs:"] {
        #expect(run.output.contains(header))
      }
      #expect(run.text.contains("passed 6 / scored 6 · skipped 3"))
      #expect(run.text.contains("tokens: 6000 in, 15000 out"))
      // 2,000 in at $4 and 5,000 out at $20 per million a run.
      #expect(run.text.contains("so far: 2 calls, 2000 in, 5000 out tokens, $0.11"))
      #expect(run.text.contains("so far: 4 calls, 4000 in, 10000 out tokens, $0.22"))
      #expect(run.text.contains("so far: 6 calls, 6000 in, 15000 out tokens, $0.32"))
      let one = await Self.run(Self.base + ["--run"])
      #expect(!one.text.contains("so far:"))
    }

    /// The median of the ordinary calls with a reply is the middle one; of an even count, the
    /// upper of the two middle ones, as `median` in `MoonShineImport.swift` takes it.
    @Test func theMedianIsTheMiddleCall() async {
      let odd = await Self.run(
        Self.base + ["--runs", "3", "--run"], seconds: [1, 70, 9, 70, 2, 70])
      #expect(odd.text.contains("ordinary calls with a reply: median 2.0 s, slowest 9.0 s"))
      let even = await Self.run(Self.base + ["--runs", "2", "--run"], seconds: [1, 70, 9, 70])
      #expect(even.text.contains("ordinary calls with a reply: median 9.0 s, slowest 9.0 s"))
    }

    /// Failures that return at once do not pull the median down (critic 3).
    @Test func theMedianIsOverCallsWithAReply() async {
      let run = await Self.run(
        Self.base + ["--run"],
        answers: ["фортепиано": .failure(.overloaded), "practised": .success(Self.spanishReply)],
        seconds: [0.4, 50])
      #expect(run.text.contains("ordinary calls with a reply: none"))
      #expect(run.text.contains("failed calls: overloaded 1, slowest 0.4 s"))
    }

    @Test func aProviderFailureIsAFailedCaseWithItsTimeAndNoUsage() async {
      let run = await Self.run(
        Self.base + ["--run"],
        answers: ["фортепиано": .failure(.timeout), "practised": .success(Self.spanishReply)],
        seconds: [121, 30])
      #expect(run.text.contains("passed 1 / scored 2"))
      #expect(run.text.contains("failed by the provider: 1 (timeout 1)"))
      #expect(run.text.contains("calls with no usage reported: 1 (timeout 1), at most $"))
      #expect(run.text.contains("ordinary calls with a reply: none"))
      #expect(run.text.contains("ordinary calls over 60 s: ru-01"))
      #expect(run.text.contains("failed calls: timeout 1, slowest 121.0 s"))
      #expect(run.text.contains("timeouts: 1"))
    }

    @Test func noTextOfACaseIsPrinted() async {
      let run = await Self.run(Self.base + ["--run"])
      for word in ["фортепиано", "Spanish", "19:00", "practised", "Гаммы", "sk-invented"] {
        #expect(!run.text.contains(word))
      }
    }

    // MARK: --details (lt3c-run1 § 4)

    static let oneFails: [String: Result<AIReply, AIFailure>] = [
      "фортепиано": .success(pianoReply), "practised": .failure(.timeout),
    ]

    @Test func detailsShowTheFailedCasesRowsAndNoText() async {
      let run = await Self.run(Self.base + ["--run", "--details"], answers: Self.oneFails)
      #expect(run.code == 0)
      #expect(run.text.contains("details en-01:"))
      #expect(run.text.contains("  read: provider timeout"))
      #expect(run.text.contains("  1 expected: activity 2027-03-10 18:00-19:10 line:spanish"))
      #expect(!run.text.contains("details ru-01"))
      for word in ["фортепиано", "Spanish", "practised", "Гаммы", "sk-invented"] {
        #expect(!run.text.contains(word))
      }
    }

    @Test func withoutDetailsNoRowIsPrinted() async {
      let run = await Self.run(Self.base + ["--run"], answers: Self.oneFails)
      #expect(!run.text.contains("details "))
      #expect(!run.text.contains("18:00"))
    }

    @Test func detailsAreRefusedForAnyOtherSet() async {
      for tail in [["--details"], ["--details", "--run"]] {
        let run = await Self.run(Self.base + tail, ownSet: false)
        #expect(run.code == 2)
        #expect(run.keyReads == 0 && run.sends == 0)
        #expect(run.text.contains("--details: only for the repository's own invented set"))
        #expect(!run.text.contains("cases:"))
      }
      let plain = await Self.run(Self.base, ownSet: false)
      #expect(plain.code == 0)
    }

    /// The own set is the file under the repository this tool was built from, a regular file:
    /// never a copy elsewhere, and never a link in its place.
    @Test func theOwnSetIsTheRepositorysRegularFile() throws {
      let own = EvalDictation.repository.appending(path: EvalDictation.setPath)
      #expect(
        EvalDictation.isOwnSet(
          atPath: own.path(percentEncoded: false), repository: EvalDictation.repository))
      let folder = FileManager.default.temporaryDirectory
        .appending(path: "eval-own-set-\(UUID().uuidString)")
      defer { try? FileManager.default.removeItem(at: folder) }
      let copy = folder.appending(path: EvalDictation.setPath)
      try FileManager.default.createDirectory(
        at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
      try Data("{}".utf8).write(to: copy)
      let copyPath = copy.path(percentEncoded: false)
      #expect(!EvalDictation.isOwnSet(atPath: copyPath, repository: EvalDictation.repository))
      #expect(EvalDictation.isOwnSet(atPath: copyPath, repository: folder))
      try FileManager.default.removeItem(at: copy)
      try FileManager.default.createSymbolicLink(at: copy, withDestinationURL: own)
      #expect(!EvalDictation.isOwnSet(atPath: copyPath, repository: folder))
      #expect(!EvalDictation.isOwnSet(atPath: copyPath + ".absent", repository: folder))
    }
  }

#endif
