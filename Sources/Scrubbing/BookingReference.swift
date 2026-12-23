/// A narrow built-in detector matching the example rule in RULES.md.
public enum BookingReference {
  public static let rule = DetectorRule(
    id: "travel.confirmation", before: ["Confirmation", "Booking reference"],
    length: 6, requireDigit: true, requireLetter: true, excludedPrefix: "TEST")
  public static let version = rule.id + "@1"

  /// Conceal the entire input on failure. Publication uses the throwing API to hold the record.
  public static func scrub(_ input: String) -> ScrubbedText {
    (try? rule.scrub(input)) ?? ScrubbedText(text: "•••", masks: [0..<"•••".utf8.count])
  }
}

/// This report includes the original strings and is limited to built-in fictional cases.
public struct RuleReport: Codable, Equatable, Sendable {
  public let rule: DetectorRule
  public let cases: [RuleCaseResult]
  public let passed: Bool
}

public struct RuleCaseResult: Codable, Equatable, Sendable {
  public let input: String
  public let expected: String
  public let actual: String
  public let masked: String
  public let passed: Bool
}

extension DetectorRule {
  /// Exercise the draft against fixed positive, negative and boundary cases without saving it.
  public func evaluate() throws -> RuleReport {
    let examples = [
      ("Flight UA123 · Confirmation X7K2PQ", "X7K2PQ"),
      ("Booking reference: ABC123", "ABC123"),
      ("Flight UA123", ""),
      ("Confirmation TEST01", ""),
      ("Confirmation 123456", ""),
      ("Confirmation ABCDEF", ""),
      ("Confirmation ABC1234", ""),
    ]
    let cases = try examples.map { input, expected in
      let bytes = Array(input.utf8)
      let matches = try find(in: bytes)
      let actual = matches.map { String(decoding: bytes[$0], as: UTF8.self) }.joined(
        separator: ", ")
      let masked = ScrubbedText.mask(bytes, at: matches)
      return RuleCaseResult(
        input: input, expected: expected, actual: actual, masked: masked.text,
        passed: actual == expected)
    }
    return RuleReport(rule: self, cases: cases, passed: cases.allSatisfy(\.passed))
  }
}
