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
      set: Data? = set
    ) async -> Run {
      let printed = Printed()
      let provider = FakeProvider(answers, printed: printed)
      let keyReads = Mutex(0)
      let times = Mutex(seconds)
      let code = await EvalDictation.run(
        arguments: arguments, set: set,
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
        EvalDictation.options(Self.base + ["--effort", "high", "--runs", "3", "--run"])
          == EvalDictation.Options(model: "claude-opus-5-5", effort: .high, runs: 3, run: true))
      #expect(
        EvalDictation.options(Self.base)
          == EvalDictation.Options(model: "claude-opus-5-5", effort: .low, runs: 1, run: false))
    }

    static let refused: [[String]] = {
      let tails: [[String]] = [
        ["--runs", "0"], ["--runs", "11"], ["--runs", "x"], ["--run", "--run"],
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

    @Test func withoutRunItPrintsTheEstimateAndReadsNoKey() async {
      let run = await Self.run(Self.base)
      #expect(run.code == 0)
      #expect(run.keyReads == 0 && run.sends == 0)
      #expect(run.text.contains("cases: 2 scored, 1 skipped"))
      // 2 calls × (1,500 × $4 + 2,600 × $20) / 1M; the worst with 16,000 out.
      #expect(run.text.contains("about $0.12"))
      #expect(run.text.contains("at worst $0.65"))
    }

    @Test func theEstimateDependsOnTheEffortAndTheRuns() async {
      let high = await Self.run(Self.base + ["--effort", "high"])
      #expect(high.text.contains("about $0.27"))  // 2 × (1,500 × 4 + 6,500 × 20) / 1M
      let three = await Self.run(Self.base + ["--runs", "3"])
      #expect(three.text.contains("about $0.35"))
      let unpriced = await Self.run(["--provider", "claude", "--model", "model-without-price"])
      #expect(unpriced.text.contains("n/a"))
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
      #expect(printed.contains("about $0.12"))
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
      #expect(run.text.contains("ordinary: median 12.0 s, slowest 12.0 s, over 60 s: none"))
      #expect(run.text.contains("long en-01: 70.0 s"))
    }

    @Test func aProviderFailureIsAFailedCaseWithItsTimeAndNoUsage() async {
      let run = await Self.run(
        Self.base + ["--run"],
        answers: ["фортепиано": .failure(.timeout), "practised": .success(Self.spanishReply)],
        seconds: [121, 30])
      #expect(run.text.contains("passed 1 / scored 2"))
      #expect(run.text.contains("failed by the provider: 1 (timeout 1)"))
      #expect(run.text.contains("calls with no usage reported: 1 (timeout 1), at most $0.33 each"))
      #expect(run.text.contains("ordinary: median 121.0 s, slowest 121.0 s, over 60 s: ru-01"))
      #expect(run.text.contains("timeouts: 1"))
    }

    @Test func noTextOfACaseIsPrinted() async {
      let run = await Self.run(Self.base + ["--run"])
      for word in ["фортепиано", "Spanish", "19:00", "practised", "Гаммы", "sk-invented"] {
        #expect(!run.text.contains(word))
      }
    }
  }

#endif
