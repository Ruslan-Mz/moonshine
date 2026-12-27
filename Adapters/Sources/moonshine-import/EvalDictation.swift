import AIAdapter
import AssistantKeychain
import Foundation
import MoonShineCore

#if os(macOS)

  /// `moonshine-import eval-dictation` (plan LT3c § 4): the invented set through the app's request
  /// and reading against one model, for the owner's own terminal. Prints counts, kinds, case ids,
  /// seconds and dollars only: never a dictation, a reply, a name or the key.
  enum EvalDictation {
    static let setPath = "fixtures/eval/dictations.json"
    static let usage =
      "usage: moonshine-import eval-dictation --provider claude --model <id> "
      + "[--effort low|medium|high] [--runs 1-10] [--run]"

    /// Tokens per call for the estimate: the input, the output by effort, and the output at worst.
    static let inputTokens = 1_500
    static let outputTokens: [AIEffort: Int] = [.low: 2_600, .medium: 4_000, .high: 6_500]
    static let longCall: Duration = .seconds(60)

    struct Options: Equatable {
      var model: String
      var effort: AIEffort
      var runs: Int
      var run: Bool
    }

    /// The terminal, through closures, so tests never reach one.
    struct IO: Sendable {
      let isTerminal: @Sendable () -> Bool
      let readLine: @Sendable () -> String?
      let print: @Sendable (String) -> Void
    }

    /// Nil unless the arguments are exactly the command's: each option once, nothing unknown.
    static func options(_ arguments: [String]) -> Options? {
      var values: [String: String] = [:]
      var run = false
      var rest = arguments[...]
      while let flag = rest.popFirst() {
        if flag == "--run" {
          guard !run else { return nil }
          run = true
          continue
        }
        guard ["--provider", "--model", "--effort", "--runs"].contains(flag),
          values[flag] == nil, let value = rest.popFirst()
        else { return nil }
        values[flag] = value
      }
      guard values["--provider"] == "claude", let model = values["--model"],
        let effort = AIEffort(rawValue: values["--effort"] ?? "low"),
        let runs = Int(values["--runs"] ?? "1"), (1...10).contains(runs)
      else { return nil }
      return Options(model: model, effort: effort, runs: runs, run: run)
    }

    /// The command. Every source of the outside world is a parameter with no default; only `main`
    /// passes the live ones (LT3 plan § 3.7).
    static func run(
      arguments: [String], set data: Data?, readKey: @Sendable () -> KeyRead,
      makeProvider: @Sendable (AssistantKey, String) -> Result<any AIProvider, ClaudeSetupProblem>,
      startTimer: @Sendable () -> @Sendable () -> Duration, io: IO
    ) async -> Int32 {
      guard let options = options(arguments), ClaudeProvider.isValidModel(options.model) else {
        io.print(usage)
        return 2
      }
      guard let data else {
        io.print("set: not found; run from the repository root")
        return 1
      }
      let set: DictationSet
      switch DictationSet.decode(data) {
      case .failure(let problem):
        io.print("set: \(problem.rawValue)")
        return 1
      case .success(let read): set = read
      }
      let scored = set.cases.filter { $0.after == nil }
      let skipped = set.cases.count - scored.count
      let calls = scored.count * options.runs
      io.print("cases: \(scored.count) scored, \(skipped) skipped")
      let price = ClaudePrices.perMillion(model: options.model)
      let worstCall = price.map {
        cost(input: inputTokens, output: LogByTextRequest.maxOutputTokens, $0)
      }
      let about = price.map {
        cost(input: inputTokens, output: outputTokens[options.effort] ?? 0, $0) * Double(calls)
      }
      io.print(
        "estimate for \(calls) calls at \(options.effort.rawValue): about \(dollars(about)); "
          + "at worst \(dollars(worstCall.map { $0 * Double(calls) }))")
      guard options.run else { return 0 }

      // The owner's own terminal, and his typed yes, before the key is read (decisions, 5).
      guard io.isTerminal() else {
        io.print("--run needs your own terminal; nothing was read or sent")
        return 2
      }
      io.print("Type yes to send \(calls) calls:")
      guard io.readLine() == "yes" else {
        io.print("nothing was read or sent")
        return 1
      }
      let key: AssistantKey
      switch readKey() {
      case .absent:
        io.print("key: none")
        return 1
      case .failed(let failure):
        io.print("key: \(failure.rawValue)")
        return 1
      case .found(let found): key = found
      }
      let provider: any AIProvider
      switch makeProvider(key, options.model) {
      case .failure(.key):
        io.print("key: wrong shape")
        return 1
      case .failure(.model):
        io.print(usage)
        return 2
      case .success(let made): provider = made
      }

      var all = DictationSummary()
      var timings: [(id: String, long: Bool, time: Duration, failure: AIFailure?)] = []
      var tokensIn = 0
      var tokensOut = 0
      for run in 1...options.runs {
        var summary = DictationSummary()
        summary.skipped = skipped
        for item in scored {
          switch DictationEval.request(item, in: set, effort: options.effort) {
          case .failure(let failure):
            summary.add(
              DictationEval.score(
                item, in: set, sent: SentToModel(lineKeys: [], categoryKeys: [], names: []),
                reply: .failure(failure)))
          case .success(let (request, sent)):
            let stop = startTimer()
            let result = await provider.send(request)
            let time = stop()
            if case .success(let reply) = result {
              tokensIn += reply.inputTokens
              tokensOut += reply.outputTokens
            }
            timings.append((item.id, item.long, time, result.failedWith))
            summary.add(DictationEval.score(item, in: set, sent: sent, reply: result.map(\.text)))
          }
        }
        io.print("run \(run):")
        for line in summary.lines { io.print(line) }
        for score in summary.scores { all.add(score) }
      }
      if options.runs > 1 {
        all.skipped = skipped * options.runs
        io.print("all runs:")
        for line in all.lines { io.print(line) }
      }

      // Cost from the reported usage; a failure reports none (critic 2).
      io.print("tokens: \(tokensIn) in, \(tokensOut) out")
      let paid = price.map { cost(input: tokensIn, output: tokensOut, $0) }
      io.print("cost of calls with a reply: \(dollars(paid))")
      let noUsage = timings.compactMap { $0.failure?.rawValue }
      io.print(
        "calls with no usage reported: \(noUsage.count)"
          + (noUsage.isEmpty ? "" : " (\(counted(noUsage))), at most \(dollars(worstCall)) each"))

      // Times, failures included; the long text apart (critic 3; decisions, 6).
      let ordinary = timings.filter { !$0.long }
      let times = ordinary.map(\.time).sorted()
      let slow = ordinary.filter { $0.time > longCall }.map(\.id)
      if let slowest = times.last {
        io.print(
          "ordinary: median \(seconds(times[times.count / 2])), slowest \(seconds(slowest)), "
            + "over 60 s: \(slow.isEmpty ? "none" : slow.joined(separator: ", "))")
      }
      for long in timings where long.long {
        io.print("long \(long.id): \(seconds(long.time))")
      }
      io.print("timeouts: \(timings.filter { $0.failure == .timeout }.count)")
      return 0
    }

    static func cost(input: Int, output: Int, _ price: (input: Decimal, output: Decimal))
      -> Double
    {
      let perMillion = Decimal(input) * price.input + Decimal(output) * price.output
      return NSDecimalNumber(decimal: perMillion).doubleValue / 1_000_000
    }

    static func dollars(_ value: Double?) -> String {
      value.map { String(format: "$%.2f", $0) } ?? "n/a"
    }

    static func seconds(_ duration: Duration) -> String {
      let (whole, atto) = duration.components
      return String(format: "%.1f s", Double(whole) + Double(atto) / 1e18)
    }

    static func counted(_ names: [String]) -> String {
      let counts = Dictionary(names.map { ($0, 1) }, uniquingKeysWith: +)
      return counts.keys.sorted().map { "\($0) \(counts[$0]!)" }.joined(separator: ", ")
    }

    // MARK: The live sources, for `main` only

    @Sendable static func liveProvider(_ key: AssistantKey, _ model: String)
      -> Result<any AIProvider, ClaudeSetupProblem>
    {
      ClaudeProvider.make(key: key.value, model: model).map { $0 as any AIProvider }
    }

    @Sendable static func liveTimer() -> @Sendable () -> Duration {
      let clock = ContinuousClock()
      let start = clock.now
      return { clock.now - start }
    }

    static func liveIO() -> IO {
      IO(
        isTerminal: { isatty(STDIN_FILENO) == 1 && isatty(STDOUT_FILENO) == 1 },
        readLine: { Swift.readLine() },
        print: { Swift.print($0) })
    }
  }

  extension Result {
    var failedWith: Failure? {
      if case .failure(let failure) = self { return failure }
      return nil
    }
  }

#endif
