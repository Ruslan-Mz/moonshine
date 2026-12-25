import Foundation
import Testing

@testable import MoonShineCore

/// The model's reply for Log by text, as data (spec LT1; plan LT1 revision 2, § 3.1). Every word
/// here is invented.
@Suite struct TextExtractionTests {
  static func decode(_ json: String) -> Result<TextExtraction, ExtractionProblem> {
    TextExtraction.decode(Data(json.utf8))
  }

  static func clock(_ h: Int, _ m: Int) -> ClockTime { ClockTime(hour: h, minute: m)! }

  static let wake = #"{"kind":"wake","word":"встал"}"#

  /// One item in an otherwise valid reply.
  static func item(_ item: String) -> String { #"{"items":[\#(item)]}"# }

  @Test func aReplyDecodesItsItemsAndDay() throws {
    let json = """
      {"items":[
        {"kind":"activity","name":"работал","part":"вечером",
         "start":{"span":"с 20:10","value":"20:10"},"end":{"span":"до 21:05","value":"21:05"},
         "candidates":["core"]},
        {"kind":"activity","name":"умывался","then":"потом",
         "duration":{"span":"9 минут","value":9},"start":null,"end":null},
        {"kind":"bed","word":"лёг","at":{"span":"в 22:00"}},
        {"kind":"wake","word":"проснулся","at":{"span":"в 6:40","value":"06:40"}}],
       "day":{"span":"вчера","value":"2027-02-02"}}
      """
    let decoded = try Self.decode(json).get()
    #expect(
      decoded
        == TextExtraction(
          items: [
            .activity(
              ExtractedActivity(
                name: "работал", part: "вечером",
                start: Spoken(span: "с 20:10", model: .value(Self.clock(20, 10))),
                end: Spoken(span: "до 21:05", model: .value(Self.clock(21, 5))),
                candidates: ["core"])),
            .activity(
              ExtractedActivity(
                name: "умывался", then: "потом",
                duration: Spoken(span: "9 минут", model: .value(9)))),
            .bed(word: "лёг", at: Spoken(span: "в 22:00")),
            .wake(
              word: "проснулся", at: Spoken(span: "в 6:40", model: .value(Self.clock(6, 40)))),
          ],
          day: Spoken(span: "вчера")))
  }

  @Test func aBoundaryWithoutItsTimeIsStillAnItem() throws {
    let decoded = try Self.decode(Self.item(#"{"kind":"wake","word":"встал"}"#)).get()
    #expect(decoded.items == [.wake(word: "встал", at: nil)])
    let null = try Self.decode(Self.item(#"{"kind":"bed","word":"отбой","at":null}"#)).get()
    #expect(null.items == [.bed(word: "отбой", at: nil)])
  }

  /// A9: a model value out of range is that value's problem, never the reply's.
  @Test(arguments: [
    #"{"kind":"activity","name":"a","end":{"span":"до 24:00","value":"24:00"}}"#,
    #"{"kind":"activity","name":"a","end":{"span":"до 7","value":"7"}}"#,
    #"{"kind":"activity","name":"a","end":{"span":"до 7:60","value":"7:60"}}"#,
    #"{"kind":"activity","name":"a","duration":{"span":"много","value":1441}}"#,
  ])
  func aValueOutOfRangeStaysWithItsRow(_ item: String) throws {
    let decoded = try Self.decode(Self.item(item)).get()
    guard case .activity(let activity) = decoded.items.first else {
      Issue.record("not an activity")
      return
    }
    #expect(activity.end?.model == .outOfRange || activity.duration?.model == .outOfRange)
  }

  /// Code alone reads a day (plan revision 2 § 3.4): a model value an older schema asked for is
  /// not read, whatever it says.
  @Test(arguments: ["2027-02-30", "2027-02-02", "2027-+2-+3"])
  func aDaysModelValueIsNotRead(_ value: String) throws {
    let json = #"{"items":[\#(Self.wake)],"day":{"span":"вчера","value":"\#(value)"}}"#
    #expect(try Self.decode(json).get().day == Spoken(span: "вчера"))
  }

  /// Every property is required, so a value the model did not read is `""` or `0` (§ 4.3).
  @Test func anEmptyClockAndZeroMinutesAreNoValue() throws {
    let item = Self.item(
      #"{"kind":"activity","name":"a","then":null,"part":null,"#
        + #""start":{"span":"в восемь","value":""},"end":null,"#
        + #""duration":{"span":"немного","value":0},"candidates":[]}"#)
    #expect(
      try Self.decode(item).get().items == [
        .activity(
          ExtractedActivity(
            name: "a", start: Spoken(span: "в восемь"), duration: Spoken(span: "немного")))
      ])
  }

  /// The system text teaches `""` for what was not read, so `""` as a span is a span not said:
  /// `then`, `part` and a clock's or a duration's span read as none, not as a refused reply
  /// (PR #123 round 1). Whitespace alone and a control character stay refused.
  @Test func anEmptySpanIsNoSpan() throws {
    let item = Self.item(
      #"{"kind":"activity","name":"a","then":"","part":"","#
        + #""start":{"span":"","value":""},"end":{"span":"","value":"21:00"},"#
        + #""duration":{"span":"","value":0},"candidates":[]}"#)
    #expect(try Self.decode(item).get().items == [.activity(ExtractedActivity(name: "a"))])
    #expect(
      try Self.decode(Self.item(#"{"kind":"wake","word":"встал","at":{"span":"","value":""}}"#))
        .get().items == [.wake(word: "встал", at: nil)])
  }

  /// `""` where the reply must give words (a name, a boundary's word, a day's span, a candidate) is
  /// read too, never a refused reply: a name or a word blocks its own row in the reading, a day is
  /// none, a candidate is left out (PR #123, the architect's finding before the merge).
  @Test func anEmptyNameWordDayOrCandidateIsReadNotRefused() {
    let named = Self.item(#"{"kind":"activity","name":"","duration":{"span":"час","value":60}}"#)
    #expect(
      Self.decode(named)
        == .success(
          TextExtraction(items: [
            .activity(
              ExtractedActivity(name: "", duration: Spoken(span: "час", model: .value(60))))
          ])))
    #expect(
      Self.decode(Self.item(#"{"kind":"bed","word":"","at":null}"#))
        == .success(TextExtraction(items: [.bed(word: "", at: nil)])))
    #expect(
      Self.decode(#"{"items":[\#(Self.wake)],"day":{"span":""}}"#)
        == .success(TextExtraction(items: [.wake(word: "встал", at: nil)])))
    #expect(
      Self.decode(Self.item(#"{"kind":"activity","name":"a","candidates":["","core",""]}"#))
        == .success(
          TextExtraction(items: [.activity(ExtractedActivity(name: "a", candidates: ["core"]))])))
  }

  /// Whitespace alone or a control character in a name or a word is still a refused reply.
  @Test(arguments: [
    #"{"kind":"activity","name":" "}"#, #"{"kind":"activity","name":"a\u0001"}"#,
    #"{"kind":"wake","word":"  "}"#, #"{"kind":"activity","name":"a","candidates":[" "]}"#,
  ])
  func aBlankOrControlNameStillRefusesTheReply(_ item: String) {
    #expect(Self.decode(Self.item(item)) == .failure(.spanInvalid))
  }

  /// The 5.5-class models do not keep an enum's case (§ 4.3); only ASCII letters fold.
  @Test func aKindIsReadWhateverItsAsciiCase() throws {
    #expect(
      try Self.decode(Self.item(#"{"kind":"WAKE","word":"встал"}"#)).get().items == [
        .wake(word: "встал", at: nil)
      ])
    #expect(
      try Self.decode(Self.item(#"{"kind":"Activity","name":"a"}"#)).get().items == [
        .activity(ExtractedActivity(name: "a"))
      ])
    #expect(Self.decode(Self.item(#"{"kind":"wakе","word":"встал"}"#)) == .failure(.unknownKind))
    // The Kelvin sign, which Unicode lowercasing turns into "k" (PR #123 round 1).
    #expect(
      Self.decode(Self.item(#"{"kind":"wa\u212Ae","word":"встал"}"#)) == .failure(.unknownKind))
  }

  /// The earlier models' limits (plan revision 2 § 2): at most 16 properties with a union (`anyOf`
  /// or a type array) and 24 optional ones, each `$ref` counted where it is used.
  @Test func theSchemaStaysWithinTheUnionAndOptionalLimits() throws {
    let schema = try #require(
      JSONSerialization.jsonObject(with: Data(TextExtraction.schema.utf8)) as? [String: Any])
    let defs = try #require(schema["$defs"] as? [String: Any])
    var unions = 0
    var optional = 0
    func walk(_ value: Any) {
      guard var object = value as? [String: Any] else {
        (value as? [Any])?.forEach(walk)
        return
      }
      if let ref = object["$ref"] as? String, let name = ref.split(separator: "/").last,
        let target = defs[String(name)] as? [String: Any]
      {
        object = target
      }
      if object["anyOf"] != nil || object["type"] is [Any] { unions += 1 }
      if let properties = object["properties"] as? [String: Any] {
        let required = Set(object["required"] as? [String] ?? [])
        optional += properties.keys.filter { !required.contains($0) }.count
      }
      for (key, child) in object where key != "$defs" { walk(child) }
    }
    walk(schema)
    #expect(unions == 8)
    #expect(unions <= 16)
    #expect(optional == 0)
  }

  static let refusals: [(String, ExtractionProblem)] = [
    ("not json", .notJSON),
    ("[]", .wrongType),
    ("{}", .missingField),
    (#"{"items":[]}"#, .noItems),
    (#"{"items":[{"kind":"wake","word":"встал"}],"note":"x"}"#, .unknownField),
    (item(#"{"kind":"nap"}"#), .unknownKind),
    (item(#"{"name":"a"}"#), .missingField),
    (item(#"{"kind":"activity"}"#), .missingField),
    (item(#"{"kind":"activity","name":7}"#), .wrongType),
    (item(#"{"kind":"activity","name":"a","mood":"ok"}"#), .unknownField),
    (
      item(#"{"kind":"wake","word":"встал","at":{"span":"в 6","value":"06:00","why":"x"}}"#),
      .unknownField
    ),
    // Owner, PR #117 round 1: a boundary carries the word that says it.
    (item(#"{"kind":"wake","at":{"span":"в 6"}}"#), .missingField),
    // An empty word blocks its row only (PR #123, before the merge); a blank one is refused.
    (item(#"{"kind":"bed","word":" "}"#), .spanInvalid),
    (item(#"{"kind":"bed","word":"лёг","note":"x"}"#), .unknownField),
    (
      item(#"{"kind":"activity","name":"a","duration":{"span":"8 минут","value":"8"}}"#), .wrongType
    ),
    (item(#"{"kind":"activity","name":"a","candidates":["a","b","c","d"]}"#), .tooManyCandidates),
    (item(#"{"kind":"activity","name":"   "}"#), .spanInvalid),
    (item(#"{"kind":"activity","name":"a\nb"}"#), .spanInvalid),
    (item(#"{"kind":"activity","name":"a\u202eb"}"#), .spanInvalid),
    (item(#"{"kind":"activity","name":"\#(String(repeating: "я", count: 201))"}"#), .spanInvalid),
    (
      item(
        #"{"kind":"activity","name":"a","candidates":["\#(String(repeating: "k", count: 65))"]}"#),
      .spanInvalid
    ),
    // PR #117 round 1: the rule holds for every span, not only the name.
    (item(#"{"kind":"activity","name":"a","then":" "}"#), .spanInvalid),
    (item(#"{"kind":"activity","name":"a","part":"a\u202eb"}"#), .spanInvalid),
    (item(#"{"kind":"activity","name":"a","start":{"span":" "}}"#), .spanInvalid),
    (item(#"{"kind":"activity","name":"a","end":{"span":"a\nb"}}"#), .spanInvalid),
    (item(#"{"kind":"activity","name":"a","duration":{"span":" "}}"#), .spanInvalid),
    (item(#"{"kind":"wake","word":"встал","at":{"span":"\t"}}"#), .spanInvalid),
    (#"{"items":[{"kind":"wake","word":"встал"}],"day":{"span":"a\u2066b"}}"#, .spanInvalid),
    (item(#"{"kind":"activity","name":"a","candidates":"core"}"#), .wrongType),
  ]

  @Test(arguments: refusals)
  func aReplyOfAnotherShapeIsRefused(_ json: String, _ problem: ExtractionProblem) {
    #expect(Self.decode(json) == .failure(problem))
  }

  @Test func atMostTwoHundredItems() throws {
    let items = Array(repeating: Self.wake, count: 201).joined(separator: ",")
    #expect(Self.decode(#"{"items":[\#(items)]}"#) == .failure(.tooManyItems))
    let enough = Array(repeating: Self.wake, count: 200).joined(separator: ",")
    #expect(try Self.decode(#"{"items":[\#(enough)]}"#).get().items.count == 200)
  }

  /// PR #117 round 1: each limit is reached as well as passed.
  @Test func theLimitsThemselvesRead() throws {
    let key = String(repeating: "k", count: 64)
    let item = Self.item(
      #"{"kind":"activity","name":"a","candidates":["a","b","\#(key)"],"#
        + #""duration":{"span":"24 часа","value":1440}}"#)
    let decoded = try Self.decode(item).get()
    #expect(
      decoded.items == [
        .activity(
          ExtractedActivity(
            name: "a", duration: Spoken(span: "24 часа", model: .value(1440)),
            candidates: ["a", "b", key]))
      ])
  }

  /// PR #117 round 1: a number `Int` cannot hold, or not a whole one, is that row's problem.
  @Test(arguments: ["100000000000000000000", "30.5", "-5"])
  func aNumberThatIsNoLengthStaysWithItsRow(_ value: String) throws {
    let item = Self.item(
      #"{"kind":"activity","name":"a","duration":{"span":"долго","value":\#(value)}}"#)
    let decoded = try Self.decode(item).get()
    #expect(
      decoded.items == [
        .activity(ExtractedActivity(name: "a", duration: Spoken(span: "долго", model: .outOfRange)))
      ])
  }

  @Test func aReplyOverItsBytesIsRefusedUnread() {
    let padding = String(repeating: " ", count: TextExtraction.maxReplyBytes)
    #expect(Self.decode(Self.item(Self.wake) + padding) == .failure(.tooLarge))
  }

  /// `TextSpans` takes an item's own words first.
  @Test func anItemsSpansStartWithItsOwnWords() {
    let activity = ExtractedActivity(
      name: "n", then: "t", part: "p", start: Spoken(span: "s"), end: Spoken(span: "e"),
      duration: Spoken(span: "d"))
    #expect(ExtractedItem.activity(activity).spans == ["n", "t", "p", "s", "e", "d"])
    #expect(ExtractedItem.wake(word: "w", at: Spoken(span: "a")).spans == ["w", "a"])
    #expect(ExtractedItem.bed(word: "b", at: nil).spans == ["b", nil])
  }

  @Test func aSpanOfTwoHundredScalarsReads() throws {
    let name = String(repeating: "я", count: 200)
    let decoded = try Self.decode(Self.item(#"{"kind":"activity","name":"\#(name)"}"#)).get()
    #expect(decoded.items == [.activity(ExtractedActivity(name: name))])
  }

  /// A10: a refusal names a kind only; nothing of the reply reaches it.
  @Test func aRefusalCarriesNothingOfTheReply() {
    let replies = [
      #"{"items":[{"kind":"activity","name":"SECRETWORD","x":1}]}"#,
      #"{"items":[{"kind":"activity","name":"SECRETWORD","duration":{"span":"SECRETWORD","value":"SECRETWORD"}}]}"#,
      #"{"SECRETWORD":1}"#,
      #"{"items":"SECRETWORD"}"#,
      "SECRETWORD",
    ]
    for reply in replies {
      let result = Self.decode(reply)
      #expect(!String(describing: result).contains("SECRETWORD"))
      #expect(!String(reflecting: result).contains("SECRETWORD"))
    }
  }

  @Test func theOwnersTextIsBounded() {
    #expect(TextExtraction.checkText("") == .textInvalid)
    #expect(TextExtraction.checkText(" \n ") == .textInvalid)
    #expect(TextExtraction.checkText(String(repeating: "я", count: 4_001)) == .textInvalid)
    #expect(TextExtraction.checkText(String(repeating: "я", count: 4_000)) == nil)
    #expect(TextExtraction.checkText("Читал 20 минут.\nПотом спал.") == nil)
  }

  /// The schema LT3 sends names exactly the keys `decode` reads.
  @Test func theSchemaNamesExactlyTheDecodedKeys() throws {
    let schema = try JSONSerialization.jsonObject(with: Data(TextExtraction.schema.utf8))
    var keys = Set<String>()
    func collect(_ value: Any) {
      if let object = value as? [String: Any] {
        if let properties = object["properties"] as? [String: Any] {
          keys.formUnion(properties.keys)
        }
        object.values.forEach(collect)
      } else if let array = value as? [Any] {
        array.forEach(collect)
      }
    }
    collect(schema)
    #expect(
      keys == [
        "items", "day", "kind", "name", "then", "part", "start", "end", "duration", "candidates",
        "word", "at", "span", "value",
      ])
  }

  /// PR #117 round 1: the providers' structured outputs refuse array bounds beyond `minItems` 0 or 1,
  /// and string and number bounds; `decode` enforces them instead.
  @Test func theSchemaHoldsOnlyKeywordsTheModelTakes() throws {
    let schema = try JSONSerialization.jsonObject(with: Data(TextExtraction.schema.utf8))
    let refused: Set<String> = [
      "maxItems", "minLength", "maxLength", "minimum", "maximum", "exclusiveMinimum",
      "exclusiveMaximum", "multipleOf", "pattern",
    ]
    var found: [String] = []
    func walk(_ value: Any) {
      if let object = value as? [String: Any] {
        found += object.keys.filter(refused.contains)
        if let minItems = object["minItems"] as? Int, minItems > 1 { found.append("minItems") }
        object.values.forEach(walk)
      } else if let array = value as? [Any] {
        array.forEach(walk)
      }
    }
    walk(schema)
    #expect(found.isEmpty)
  }

  @Test func anExtractionPrintsItsTypeOnly() {
    let extraction = TextExtraction(items: [.activity(ExtractedActivity(name: "SECRETWORD"))])
    #expect(String(describing: extraction) == "TextExtraction")
    #expect(!String(reflecting: extraction.items).contains("SECRETWORD"))
    // PR #117 round 1: the model's value prints its type only.
    #expect(String(describing: ModelValue.value(47)) == "ModelValue<Int>")
    #expect(!String(reflecting: Spoken(span: "x", model: .value(47)).model).contains("47"))
  }
}
