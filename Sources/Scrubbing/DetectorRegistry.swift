/// A fixed, versioned pattern and its synthetic regression cases. Only metadata and the
/// declarative pattern are encoded for inspection.
public struct RegisteredDetector: Identifiable, Equatable, Encodable, Sendable {
  public let id: String
  public let name: String
  public let version: String
  public let rule: DetectorRule
  let examples: [Example]

  private enum CodingKeys: CodingKey { case id, name, version, rule }

  struct Example: Sendable, Equatable {
    let input: String
    let expected: String

    init(_ input: String, _ expected: String = "") {
      self.input = input
      self.expected = expected
    }
  }

  init(name: String, revision: Int, rule: DetectorRule, examples: [Example]) {
    self.id = rule.id
    self.name = name
    self.version = "\(rule.id)@\(revision)"
    self.rule = rule
    self.examples = examples
  }

  static let booking = Self(
    name: "Booking reference", revision: 1,
    rule: DetectorRule(
      id: "travel.confirmation", before: ["Confirmation", "Booking reference"],
      length: 6, requireDigit: true, requireLetter: true, excludedPrefix: "TEST"),
    examples: [
      Example("Flight UA123 · Confirmation X7K2PQ", "X7K2PQ"),
      Example("Booking reference: ABC123", "ABC123"),
      Example("Flight UA123"),
      Example("Confirmation TEST01"),
      Example("Confirmation 123456"),
      Example("Confirmation ABCDEF"),
      Example("Confirmation ABC1234"),
    ])

  static let meeting = Self(
    name: "Meeting passcode", revision: 1,
    rule: DetectorRule(
      id: "meeting.passcode", before: ["Passcode", "Meeting passcode"],
      length: 6, requireDigit: true, requireLetter: false, excludedPrefix: ""),
    examples: [
      Example("Studio practice · Meeting passcode 632951", "632951"),
      Example("Passcode: 3Q7WA2!", "3Q7WA2"),
      Example("Meeting ID 123456"),
      Example("Passcode ABCDEF"),
      Example("Passcode 12345"),
      Example("Passcode 1234567"),
      Example("Passcode 123456a"),
    ])
}

/// An immutable profile. Every detector sees the original bytes and shares one match budget.
public struct DetectorRegistry: Sendable {
  public static let builtIn = Self(entries: [.booking, .meeting])

  public let entries: [RegisteredDetector]
  public var version: String { entries.map(\.version).joined(separator: " + ") }

  public func scrub(_ input: String) throws -> ScrubbedText {
    guard (1...16).contains(entries.count), Set(entries.map(\.id)).count == entries.count else {
      throw DetectorError.invalidRegistry
    }
    return try ScrubbedText.scan(input, rules: entries.map(\.rule))
  }
}
