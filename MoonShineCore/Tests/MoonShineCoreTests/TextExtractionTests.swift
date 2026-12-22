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
        {"kind":"bed","at":{"span":"лёг в 22:00"}},
        {"kind":"wake","at":{"span":"проснулся в 6:40","value":"06:40"}}],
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
            .bed(Spoken(span: "лёг в 22:00")),
            .wake(Spoken(span: "проснулся в 6:40", model: .value(Self.clock(6, 40)))),
          ],
          day: Spoken(
            span: "вчера", model: .value(LocalDay(year: 2027, month: 2, day: 2)!))))
  }

  @Test func aBoundaryWithoutItsTimeIsStillAnItem() throws {
    let decoded = try Self.decode(Self.item(#"{"kind":"wake"}"#)).get()
    #expect(decoded.items == [.wake(nil)])
    let null = try Self.decode(Self.item(#"{"kind":"bed","at":null}"#)).get()
    #expect(null.items == [.bed(nil)])
  }

  /// A9: a model value out of range is that value's problem, never the reply's.
  @Test(arguments: [
    #"{"kind":"activity","name":"a","end":{"span":"до 24:00","value":"24:00"}}"#,
    #"{"kind":"activity","name":"a","end":{"span":"до 7","value":"7"}}"#,
    #"{"kind":"activity","name":"a","end":{"span":"до 7:60","value":"7:60"}}"#,
    #"{"kind":"activity","name":"a","duration":{"span":"0 минут","value":0}}"#,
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

  @Test func aDayOutOfRangeStaysWithTheDay() throws {
    let json = #"{"items":[{"kind":"wake"}],"day":{"span":"30.02","value":"2027-02-30"}}"#
    #expect(try Self.decode(json).get().day == Spoken(span: "30.02", model: .outOfRange))
  }

  static let refusals: [(String, ExtractionProblem)] = [
    ("not json", .notJSON),
    ("[]", .wrongType),
    ("{}", .missingField),
    (#"{"items":[]}"#, .noItems),
    (#"{"items":[{"kind":"wake"}],"note":"x"}"#, .unknownField),
    (item(#"{"kind":"nap"}"#), .unknownKind),
    (item(#"{"name":"a"}"#), .missingField),
    (item(#"{"kind":"activity"}"#), .missingField),
    (item(#"{"kind":"activity","name":7}"#), .wrongType),
    (item(#"{"kind":"activity","name":"a","mood":"ok"}"#), .unknownField),
    (item(#"{"kind":"wake","at":{"span":"в 6","value":"06:00","why":"x"}}"#), .unknownField),
    (
      item(#"{"kind":"activity","name":"a","duration":{"span":"8 минут","value":"8"}}"#), .wrongType
    ),
    (item(#"{"kind":"activity","name":"a","candidates":["a","b","c","d"]}"#), .tooManyCandidates),
    (item(#"{"kind":"activity","name":""}"#), .spanInvalid),
    (item(#"{"kind":"activity","name":"   "}"#), .spanInvalid),
    (item(#"{"kind":"activity","name":"a\nb"}"#), .spanInvalid),
    (item(#"{"kind":"activity","name":"a\u202eb"}"#), .spanInvalid),
    (item(#"{"kind":"activity","name":"\#(String(repeating: "я", count: 201))"}"#), .spanInvalid),
    (
      item(
        #"{"kind":"activity","name":"a","candidates":["\#(String(repeating: "k", count: 65))"]}"#),
      .spanInvalid
    ),
  ]

  @Test(arguments: refusals)
  func aReplyOfAnotherShapeIsRefused(_ json: String, _ problem: ExtractionProblem) {
    #expect(Self.decode(json) == .failure(problem))
  }

  @Test func atMostTwoHundredItems() throws {
    let items = Array(repeating: #"{"kind":"wake"}"#, count: 201).joined(separator: ",")
    #expect(Self.decode(#"{"items":[\#(items)]}"#) == .failure(.tooManyItems))
    let enough = Array(repeating: #"{"kind":"wake"}"#, count: 200).joined(separator: ",")
    #expect(try Self.decode(#"{"items":[\#(enough)]}"#).get().items.count == 200)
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
        "at", "span", "value",
      ])
  }

  @Test func anExtractionPrintsItsTypeOnly() {
    let extraction = TextExtraction(items: [.activity(ExtractedActivity(name: "SECRETWORD"))])
    #expect(String(describing: extraction) == "TextExtraction")
    #expect(!String(reflecting: extraction.items).contains("SECRETWORD"))
  }
}
