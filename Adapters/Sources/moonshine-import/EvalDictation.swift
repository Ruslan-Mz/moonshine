import AIAdapter
import AssistantKeychain
import Foundation
import MoonShineCore

#if os(macOS)

  /// `moonshine-import eval-dictation` (plan LT3c § 4): the invented set through the app's request
  /// and reading against one model, for the owner's own terminal. Prints counts, kinds, case ids,
  /// seconds and dollars only: never a dictation, a reply, a name or the key; with `--details`, also
  /// the invented set's rows of its failed cases (kinds, days, times, keys, block names).
  enum EvalDictation {
    static let setPath = "fixtures/eval/dictations.json"
    static let usage =
      "usage: moonshine-import eval-dictation --provider claude --model <id> "
      + "[--effort low|medium|high] [--runs 1-10] [--run] [--details]"

    /// The usual tokens of one call, for "about", as the live runs of 2026-12-27 measured them,
    /// thinking included in what the provider counts: about 1,740 in a call on the set as it was
    /// compared, whatever the effort; out, 160 at `low` (`claude-opus-5-5`) and 400 at `high`
    /// (`claude-sonnet-5-6`); `medium` had no run and takes `high`'s, which bounds it. The worst is
    /// `LogByTextRequest.maxOutputTokens`, and the input is bounded by the requests.
    static let inputTokens = 1_740
    static let outputTokens: [AIEffort: Int] = [.low: 160, .medium: 400, .high: 400]
    static let longCall: Duration = .seconds(60)
    /// The message framing a call adds to its request, in tokens, for the input bound.
    static let framingTokens = 50

    struct Options: Equatable {
      var model: String
      var effort: AIEffort
      var runs: Int
      var run: Bool
      var details: Bool
    }

    /// The repository this tool was built from: four folders above this file.
    static let repository = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent()

    /// Whether the set at `path` is the repository's own invented one, the only set whose rows
    /// `--details` prints (lt3c-run1 § 4): the file at `setPath` under `repository`, its folders
    /// compared after links are followed, the file itself a regular file and never a link.
    static func isOwnSet(atPath path: String, repository: URL) -> Bool {
      let read = URL(fileURLWithPath: path).absoluteURL.standardizedFileURL
      let own = repository.appending(path: setPath).standardizedFileURL
      let type = try? FileManager.default.attributesOfItem(atPath: read.path)[.type]
      return type as? FileAttributeType == .typeRegular
        && read.lastPathComponent == own.lastPathComponent
        && read.deletingLastPathComponent().resolvingSymlinksInPath()
          == own.deletingLastPathComponent().resolvingSymlinksInPath()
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
      var details = false
      var rest = arguments[...]
      while let flag = rest.popFirst() {
        if flag == "--run" {
          guard !run else { return nil }
          run = true
          continue
        }
        if flag == "--details" {
          guard !details else { return nil }
          details = true
          continue
        }
        guard ["--provider", "--model", "--effort", "--runs"].contains(flag),
          values[flag] == nil, let value = rest.popFirst()
        else { return nil }
        values[flag] = value
      }
      // `--runs` in ASCII digits with no sign or leading zero: `Int` alone would take `+3`, `03`
      // (the precedent of PR #88 round 1).
      let runsText = values["--runs"] ?? "1"
      guard values["--provider"] == "claude", let model = values["--model"],
        let effort = AIEffort(rawValue: values["--effort"] ?? "low"),
        runsText.unicodeScalars.allSatisfy({ ("0"..."9").contains($0) }), !runsText.hasPrefix("0"),
        let runs = Int(runsText), (1...10).contains(runs)
      else { return nil }
      return Options(model: model, effort: effort, runs: runs, run: run, details: details)
    }

    /// The command. Every source of the outside world is a parameter with no default; only `main`
    /// passes the live ones (LT3 plan § 3.7).
    static func run(
      arguments: [String], set data: Data?, ownSet: Bool, readKey: @Sendable () -> KeyRead,
      makeProvider: @Sendable (AssistantKey, String) -> Result<any AIProvider, ClaudeSetupProblem>,
      startTimer: @Sendable () -> @Sendable () -> Duration, io: IO
    ) async -> Int32 {
      guard let options = options(arguments), ClaudeProvider.isValidModel(options.model) else {
        io.print(usage)
        return 2
      }
      // The rows it prints are the set's own: only the invented set may be printed so.
      guard !options.details || ownSet else {
        io.print("--details: only for the repository's own invented set; nothing was read or sent")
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

      // The bound in tokens, for every model, before anything is sent (critic 1): the input is the
      // requests' own UTF-8 bytes, which no token count exceeds, and the framing; the output at
      // most `maxOutputTokens` a call, and about the effort's usual output.
      let built = scored.map { DictationEval.request($0, in: set, effort: options.effort) }
      let inputs = built.map { result -> Int in
        guard case .success(let (request, _)) = result else { return 0 }
        return request.system.utf8.count + request.user.utf8.count + request.schema.utf8.count
          + framingTokens
      }
      let input = inputs.reduce(0, +) * options.runs
      let aboutIn = min(inputTokens * calls, input)
      let aboutOut = (outputTokens[options.effort] ?? 0) * calls
      let worstOut = LogByTextRequest.maxOutputTokens * calls
      io.print(
        "estimate for \(calls) calls at \(options.effort.rawValue): input about \(aboutIn) tokens, "
          + "at most \(input) tokens; output about \(aboutOut) tokens, at most \(worstOut) tokens")
      let price = ClaudePrices.perMillion(model: options.model)
      let worstCall = price.map {
        cost(input: inputs.max() ?? 0, output: LogByTextRequest.maxOutputTokens, $0)
      }
      if let price {
        io.print(
          "cost: about \(dollars(cost(input: aboutIn, output: aboutOut, price))); "
            + "at worst \(dollars(cost(input: input, output: worstOut, price)))")
      } else {
        io.print("cost: n/a (no price known for this model; the bound in tokens stands)")
      }
      guard options.run else { return 0 }

      // A terminal and a typed yes before the key is read (decisions, 5). They stop an accident,
      // not a process set on getting round them: a pseudo-terminal passes both (critic 4). What
      // holds then is the Keychain's own dialog for the item, which trusts no program.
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
        var details: [String] = []
        for (item, request) in zip(scored, built) {
          let score: DictationCaseScore
          switch request {
          case .failure(let failure):
            score = DictationEval.score(
              item, in: set, sent: SentToModel(lineKeys: [], categoryKeys: [], names: []),
              reply: .failure(failure))
          case .success(let (request, sent)):
            let stop = startTimer()
            let result = await provider.send(request)
            let time = stop()
            if case .success(let reply) = result {
              tokensIn += reply.inputTokens
              tokensOut += reply.outputTokens
            }
            timings.append((item.id, item.long, time, result.failedWith))
            score = DictationEval.score(item, in: set, sent: sent, reply: result.map(\.text))
          }
          summary.add(score)
          if options.details { details += DictationEval.details(score, expected: item.expected) }
        }
        io.print("run \(run):")
        for line in summary.lines { io.print(line) }
        for line in details { io.print(line) }
        // What was spent so far, so a run stopped halfway shows its cost (review round 1).
        if options.runs > 1 {
          let spent = price.map { cost(input: tokensIn, output: tokensOut, $0) }
          io.print(
            "so far: \(timings.count) calls, \(tokensIn) in, \(tokensOut) out tokens, "
              + dollars(spent))
        }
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

      // Times: the median and the slowest over ordinary calls with a reply, so failures that return
      // at once do not pull it down (critic 3); every ordinary call over 60 s by id, a failure too;
      // the long text apart, deciding nothing (decisions, 6); failures by kind with their slowest.
      let ordinary = timings.filter { !$0.long }
      let replied = ordinary.filter { $0.failure == nil }.map(\.time).sorted()
      if let slowest = replied.last {
        io.print(
          "ordinary calls with a reply: median \(seconds(replied[replied.count / 2])), "
            + "slowest \(seconds(slowest))")
      } else {
        io.print("ordinary calls with a reply: none")
      }
      let slow = ordinary.filter { $0.time > longCall }.map(\.id)
      io.print("ordinary calls over 60 s: \(slow.isEmpty ? "none" : slow.joined(separator: ", "))")
      for long in timings where long.long {
        io.print("long \(long.id): \(seconds(long.time))")
      }
      let failed = timings.filter { $0.failure != nil }
      if let slowest = failed.map(\.time).max() {
        let kinds = counted(failed.compactMap { $0.failure?.rawValue })
        io.print("failed calls: \(kinds), slowest \(seconds(slowest))")
      } else {
        io.print("failed calls: none")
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
