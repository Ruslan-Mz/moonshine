import Foundation

/// Why the model's reply is not read at all: its shape, as a kind, never a word of it (spec LT1;
/// plan revision 2, A9 and A10).
public enum ExtractionProblem: String, Error, Hashable, Sendable {
  case notJSON
  case unknownField
  case wrongType
  case missingField
  case unknownKind
  case noItems
  case tooManyItems
  case tooManyCandidates
  /// A span or a key that is empty, too long, or holds a control or bidi character.
  case spanInvalid
  /// The owner's text is empty or over `TextExtraction.maxTextScalars`.
  case textInvalid
  /// Over `TextExtraction.maxReplyBytes`: no reply of 200 items of bounded spans is that long.
  case tooLarge
}

/// What the model says a value is, besides its span. A value out of range is unread for its own
/// row only, never the whole reply (A9).
public enum ModelValue<Value: Hashable & Sendable>: Hashable, Sendable, Redacted {
  case none
  case value(Value)
  case outOfRange
}

/// A value's literal words in the owner's text, and the model's reading of them.
public struct Spoken<Value: Hashable & Sendable>: Hashable, Sendable, Redacted {
  public let span: String
  public let model: ModelValue<Value>

  public init(span: String, model: ModelValue<Value> = .none) {
    self.span = span
    self.model = model
  }
}

public struct ExtractedActivity: Hashable, Sendable, Redacted {
  public let name: String
  public let then: String?
  /// "вечером", "in the morning": settles the half of a clock said without one (A6).
  public let part: String?
  public let start: Spoken<ClockTime>?
  public let end: Spoken<ClockTime>?
  public let duration: Spoken<Int>?
  /// Line or Life ops keys the model proposes, at most three (owner, 2026-12-22).
  public let candidates: [String]

  public init(
    name: String, then: String? = nil, part: String? = nil, start: Spoken<ClockTime>? = nil,
    end: Spoken<ClockTime>? = nil, duration: Spoken<Int>? = nil, candidates: [String] = []
  ) {
    self.name = name
    self.then = then
    self.part = part
    self.start = start
    self.end = end
    self.duration = duration
    self.candidates = candidates
  }
}

/// One item of the reply, in the order the text says it.
public enum ExtractedItem: Hashable, Sendable, Redacted {
  case activity(ExtractedActivity)
  /// A boundary the text says, with the word that says it («лёг», "woke up"), which
  /// `SpokenReaders.boundary` checks (owner, PR #117 round 1). One without its time is a problem
  /// of its row, not of the reply.
  case wake(word: String, at: Spoken<ClockTime>?)
  case bed(word: String, at: Spoken<ClockTime>?)

  /// The spans `TextSpans` locates, the item's own words first.
  public var spans: [String?] {
    switch self {
    case .activity(let a): [a.name, a.then, a.part, a.start?.span, a.end?.span, a.duration?.span]
    case .wake(let word, let at), .bed(let word, let at): [word, at?.span]
    }
  }
}

/// The model's reply for Log by text, as data: spans of the owner's text and what the model read
/// in them. Provider-neutral; LT3 sends `schema` and hands the reply's bytes to `decode`.
public struct TextExtraction: Hashable, Sendable, Redacted {
  public static let maxItems = LogEntries.maxRows
  public static let maxCandidates = 3
  public static let maxSpanScalars = 200
  public static let maxKeyScalars = 64
  public static let maxTextScalars = 4_000
  /// 200 items of six spans of 200 scalars at four bytes each, with their keys, stay below it.
  public static let maxReplyBytes = 1 << 20

  public let items: [ExtractedItem]
  /// A day word or a written date.
  public let day: Spoken<LocalDay>?

  public init(items: [ExtractedItem], day: Spoken<LocalDay>? = nil) {
    self.items = items
    self.day = day
  }

  /// The owner's text: 1 to `maxTextScalars` Unicode scalars, something visible.
  public static func checkText(_ text: String) -> ExtractionProblem? {
    let count = text.unicodeScalars.count
    guard (1...maxTextScalars).contains(count),
      text.contains(where: { !$0.isWhitespace })
    else { return .textInvalid }
    return nil
  }

  /// The reply refused only for its shape (A9); every decode error becomes a kind and is never
  /// passed on, since it can quote the reply (A10).
  public static func decode(_ data: Data) -> Result<TextExtraction, ExtractionProblem> {
    guard data.count <= maxReplyBytes else { return .failure(.tooLarge) }
    do {
      return .success(try JSONDecoder().decode(Reply.self, from: data).value)
    } catch let problem as ExtractionProblem {
      return .failure(problem)
    } catch DecodingError.keyNotFound {
      return .failure(.missingField)
    } catch DecodingError.typeMismatch, DecodingError.valueNotFound {
      return .failure(.wrongType)
    } catch {
      return .failure(.notJSON)
    }
  }

  /// The JSON schema of the reply, which LT3 sends; `decode` reads exactly these keys. It holds
  /// only keywords Anthropic's structured outputs take: no `maxItems`, no string or number bounds
  /// (PR #117 round 1). `decode` enforces what the schema cannot say, each as a kind:
  /// - at most 200 items (`tooManyItems`) and 3 candidates (`tooManyCandidates`);
  /// - spans of 1 to 200 Unicode scalars and keys of 1 to 64, something visible, with no control,
  ///   line break or bidi character (`spanInvalid`);
  /// - minutes 1 to 1440, a clock `HH:MM` and a day `YYYY-MM-DD` that exist, else that value is
  ///   out of range for its own row;
  /// - at most `maxReplyBytes` in all (`tooLarge`).
  public static let schema = """
    {"type":"object","additionalProperties":false,"required":["items"],
     "properties":{
      "items":{"type":"array","minItems":1,"description":"at most 200","items":{"anyOf":[
       {"type":"object","additionalProperties":false,"required":["kind","name"],"properties":{
        "kind":{"const":"activity"},"name":{"type":"string"},
        "then":{"type":["string","null"]},"part":{"type":["string","null"]},
        "start":{"$ref":"#/$defs/clock"},"end":{"$ref":"#/$defs/clock"},
        "duration":{"anyOf":[{"type":"null"},{"type":"object","additionalProperties":false,
         "required":["span"],"properties":{"span":{"type":"string"},
         "value":{"type":["integer","null"]}}}]},
        "candidates":{"type":"array","description":"at most 3","items":{"type":"string"}}}},
       {"type":"object","additionalProperties":false,"required":["kind","word"],"properties":{
        "kind":{"enum":["wake","bed"]},"word":{"type":"string"},"at":{"$ref":"#/$defs/clock"}}}]}},
      "day":{"anyOf":[{"type":"null"},{"type":"object","additionalProperties":false,
       "required":["span"],"properties":{"span":{"type":"string"},
       "value":{"type":["string","null"],"description":"YYYY-MM-DD"}}}]}},
     "$defs":{"clock":{"anyOf":[{"type":"null"},{"type":"object","additionalProperties":false,
      "required":["span"],"properties":{"span":{"type":"string"},
      "value":{"type":["string","null"],"description":"HH:MM, 24-hour"}}}]}}}
    """
}

/// The reply's decoding: every object's keys checked, every span and key bounded; a model value
/// that does not read is out of range for its own row.
private struct Reply: Decodable {
  let value: TextExtraction

  init(from decoder: any Decoder) throws {
    let top = try Key.object(decoder, ["items", "day"])
    var list = try top.nestedUnkeyedContainer(forKey: Key("items"))
    guard let count = list.count, count > 0 else { throw ExtractionProblem.noItems }
    guard count <= TextExtraction.maxItems else { throw ExtractionProblem.tooManyItems }
    var items: [ExtractedItem] = []
    while !list.isAtEnd {
      items.append(try Self.item(try list.superDecoder()))
    }
    value = TextExtraction(items: items, day: try Self.spoken(top, "day", Self.day))
  }

  /// `YYYY-MM-DD`; anything else is out of range for the day only.
  private static func day(_ text: String) -> LocalDay? {
    let parts = text.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
      parts.allSatisfy(\.isASCIIDigits),
      let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2])
    else { return nil }
    return LocalDay(year: y, month: m, day: d)
  }

  private static func item(_ decoder: any Decoder) throws -> ExtractedItem {
    let keys = try decoder.container(keyedBy: Key.self)
    let kind = try keys.decode(String.self, forKey: Key("kind"))
    switch kind {
    case "activity":
      let c = try Key.object(
        decoder,
        ["kind", "name", "then", "part", "start", "end", "duration", "candidates"])
      var candidates: [String] = []
      if c.contains(Key("candidates")), try !c.decodeNil(forKey: Key("candidates")) {
        // Counted before any is read.
        var list = try c.nestedUnkeyedContainer(forKey: Key("candidates"))
        guard (list.count ?? 0) <= TextExtraction.maxCandidates else {
          throw ExtractionProblem.tooManyCandidates
        }
        while !list.isAtEnd { candidates.append(try list.decode(String.self)) }
      }
      return .activity(
        ExtractedActivity(
          name: try span(c.decode(String.self, forKey: Key("name"))),
          then: try c.decodeIfPresent(String.self, forKey: Key("then")).map { try span($0) },
          part: try c.decodeIfPresent(String.self, forKey: Key("part")).map { try span($0) },
          start: try spoken(c, "start", clock), end: try spoken(c, "end", clock),
          duration: try minutes(c),
          candidates: try candidates.map { try span($0, limit: TextExtraction.maxKeyScalars) }))
    case "wake", "bed":
      let c = try Key.object(decoder, ["kind", "word", "at"])
      let word = try span(c.decode(String.self, forKey: Key("word")))
      let at = try spoken(c, "at", clock)
      return kind == "wake" ? .wake(word: word, at: at) : .bed(word: word, at: at)
    default: throw ExtractionProblem.unknownKind
    }
  }

  /// `HH:MM` or `H:MM`; anything else is out of range for its own row.
  private static func clock(_ text: String) -> ClockTime? {
    let parts = text.split(separator: ":", omittingEmptySubsequences: false)
    guard parts.count == 2, (1...2).contains(parts[0].count), parts[1].count == 2,
      parts.allSatisfy(\.isASCIIDigits),
      let h = Int(parts[0]), let m = Int(parts[1])
    else { return nil }
    return ClockTime(hour: h, minute: m)
  }

  private static func spoken<T>(
    _ c: KeyedDecodingContainer<Key>, _ key: String, _ read: (String) -> T?
  )
    throws -> Spoken<T>?
  {
    guard c.contains(Key(key)), try !c.decodeNil(forKey: Key(key)) else { return nil }
    let value = try Key.object(try c.superDecoder(forKey: Key(key)), ["span", "value"])
    let words = try span(value.decode(String.self, forKey: Key("span")))
    guard let text = try value.decodeIfPresent(String.self, forKey: Key("value")) else {
      return Spoken(span: words)
    }
    return Spoken(span: words, model: read(text).map { .value($0) } ?? .outOfRange)
  }

  private static func minutes(_ c: KeyedDecodingContainer<Key>) throws -> Spoken<Int>? {
    guard c.contains(Key("duration")), try !c.decodeNil(forKey: Key("duration")) else { return nil }
    let value = try Key.object(try c.superDecoder(forKey: Key("duration")), ["span", "value"])
    let words = try span(value.decode(String.self, forKey: Key("span")))
    // A number `Int` cannot hold (1e20, 30.5) is out of range for this row, not a reply that is
    // no JSON (PR #117 round 1).
    guard let number = try value.decodeIfPresent(Double.self, forKey: Key("value")) else {
      return Spoken(span: words)
    }
    guard number.rounded() == number, (1...1440).contains(number) else {
      return Spoken(span: words, model: .outOfRange)
    }
    return Spoken(span: words, model: .value(Int(number)))
  }

  /// Something visible, within the limit, with no control, line break or bidi character: the name
  /// rule of `TimeEntry`.
  private static func span(_ text: String, limit: Int = TextExtraction.maxSpanScalars) throws
    -> String
  {
    let scalars = text.unicodeScalars
    let breaks: [Unicode.GeneralCategory] = [.control, .lineSeparator, .paragraphSeparator]
    guard (1...limit).contains(scalars.count), text.contains(where: { !$0.isWhitespace }),
      !scalars.contains(where: {
        breaks.contains($0.properties.generalCategory) || $0.properties.isBidiControl
      })
    else { throw ExtractionProblem.spanInvalid }
    return text
  }
}

private struct Key: CodingKey {
  let stringValue: String
  var intValue: Int? { nil }
  init(_ string: String) { stringValue = string }
  init?(stringValue: String) { self.stringValue = stringValue }
  init?(intValue: Int) { nil }

  /// An object whose keys are all in `allowed`.
  static func object(_ decoder: any Decoder, _ allowed: Set<String>) throws
    -> KeyedDecodingContainer<Key>
  {
    let c = try decoder.container(keyedBy: Key.self)
    guard c.allKeys.allSatisfy({ allowed.contains($0.stringValue) }) else {
      throw ExtractionProblem.unknownField
    }
    return c
  }
}

extension Substring {
  /// 0–9 only: `Int(_:)` alone would take a sign (`+2`).
  fileprivate var isASCIIDigits: Bool { allSatisfy { $0.isASCII && $0.isNumber } }
}
