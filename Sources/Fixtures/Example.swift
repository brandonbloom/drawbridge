import CalendarViews
import Foundation
import Publication
import Scrubbing

public enum Example: String, CaseIterable, Codable, Sendable {
  case flight, delayed, dinner, agenda, availability

  public var calendar: CalendarView? {
    switch self {
    case .agenda: .agenda
    case .availability: .availability
    default: nil
    }
  }

  public var policy: String {
    switch self {
    case .agenda: "agenda@1 + " + Profile.version
    case .availability: "free-intervals@1"
    default: Profile.version
    }
  }

  /// The delayed flight is a new revision of the original flight.
  public var key: String { calendar?.rawValue ?? (self == .dinner ? "meal" : "journey") }

  public var text: String {
    switch self {
    case .flight: "2–3 PM · Flight UA123 · Confirmation X7K2PQ"
    case .delayed: "4–5 PM · Flight UA123 · Confirmation X7K2PQ"
    case .dinner: "6 PM · Dinner with Alex"
    case .agenda: CalendarView.agenda.sourcePreview
    case .availability: CalendarView.availability.sourcePreview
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
    return (result.artifact, result.masks.count)
  }

  static func inspect(_ example: Example) throws -> (artifact: Artifact, masks: [Range<Int>]) {
    if let calendar = example.calendar {
      let feed = try calendar.fixture()
      let bytes = Data(feed.utf8)
      guard !feed.contains("X7K2PQ"), !feed.contains("4829"),
        !feed.contains("DESCRIPTION:"), !feed.contains("ATTENDEE:"),
        feed.hasSuffix("END:VCALENDAR\r\n")
      else { throw PublicationError.invalidContent }
      let marker = bytes.range(of: Data("•••".utf8))
      switch calendar {
      case .agenda:
        guard let marker else { throw PublicationError.invalidContent }
        return (Artifact(bytes: bytes, fileType: .ics), [marker])
      case .availability:
        guard !feed.contains("SUMMARY:"), !feed.contains("UA123"), marker == nil
        else { throw PublicationError.invalidContent }
        return (Artifact(bytes: bytes, fileType: .ics), [])
      }
    }
    let result = try BookingReference.rule.scrub(example.text)
    let expected: Int = example == .dinner ? 0 : 1
    guard result.masks.count == expected, !result.text.contains("X7K2PQ") else {
      throw PublicationError.invalidContent
    }
    return (Artifact(bytes: Data(result.text.utf8)), result.masks)
  }
}
