import Foundation
import Publication
import Scrubbing

public enum Example: String, CaseIterable, Codable, Sendable {
  case flight, delayed, dinner

  /// The delayed flight is a new revision of the original flight.
  public var key: String { self == .dinner ? "meal" : "journey" }

  public var text: String {
    switch self {
    case .flight: "2–3 PM · Flight UA123 · Confirmation X7K2PQ"
    case .delayed: "4–5 PM · Flight UA123 · Confirmation X7K2PQ"
    case .dinner: "6 PM · Dinner with Alex"
    }
  }
}

public struct Review: Codable, Sendable {
  public let example: Example
  public let masked: String
  public let rule: String
  public let replacements: Int
  public let plan: Plan
  public let masks: [Range<Int>]
  public let outputName: String?

  public init(
    example: Example, masked: String, rule: String, replacements: Int, plan: Plan,
    masks: [Range<Int>] = [], outputName: String? = nil
  ) {
    self.example = example
    self.masked = masked
    self.rule = rule
    self.replacements = replacements
    self.plan = plan
    self.masks = masks
    self.outputName = outputName
  }
}

public enum Profile {
  public static let version = BookingReference.version

  public static func project(_ example: Example) throws -> (Artifact, Int) {
    let result = try inspect(example)
    return (Artifact(bytes: Data(result.text.utf8)), result.masks.count)
  }

  static func inspect(_ example: Example) throws -> ScrubbedText {
    let result = try BookingReference.rule.scrub(example.text)
    let expected: Int = example == .dinner ? 0 : 1
    guard result.masks.count == expected, !result.text.contains("X7K2PQ") else {
      throw PublicationError.invalidContent
    }
    return result
  }
}
