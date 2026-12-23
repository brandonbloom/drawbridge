/// A narrow built-in detector matching the example rule in RULES.md.
public enum BookingReference {
  public static let rule = RegisteredDetector.booking.rule
  public static let version = RegisteredDetector.booking.version

  /// Conceal the entire input on failure. Publication uses the throwing API to hold the record.
  public static func scrub(_ input: String) -> ScrubbedText {
    (try? rule.scrub(input))
      ?? ScrubbedText(text: "•••", masks: [0..<"•••".utf8.count], detectorIDs: [[rule.id]])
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
    guard let entry = DetectorRegistry.builtIn.entries.first(where: { $0.id == id }) else {
      throw DetectorError.invalidRegistry
    }
    let cases = try entry.examples.map { example in
      let input = example.input
      let expected = example.expected
      let bytes = Array(input.utf8)
      let matches = try find(in: bytes)
      let actual = matches.map { String(decoding: bytes[$0], as: UTF8.self) }.joined(
        separator: ", ")
      let masked = ScrubbedText.mask(bytes, at: matches.map { ($0, id) })
      return RuleCaseResult(
        input: input, expected: expected, actual: actual, masked: masked.text,
        passed: actual == expected)
    }
    return RuleReport(rule: self, cases: cases, passed: cases.allSatisfy(\.passed))
  }
}
