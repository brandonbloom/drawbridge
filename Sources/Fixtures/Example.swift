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
  public let maskRules: [[String]]
  public let outputName: String?

  public init(
    example: Example, masked: String, rule: String, replacements: Int, plan: Plan,
    masks: [Range<Int>] = [], maskRules: [[String]] = [], outputName: String? = nil
  ) {
    self.example = example
    self.masked = masked
    self.rule = rule
    self.replacements = replacements
    self.plan = plan
    self.masks = masks
    self.maskRules = maskRules
    self.outputName = outputName
  }
}

public enum Profile {
  public static let version = DetectorRegistry.builtIn.version

  public static func project(_ example: Example) throws -> (Artifact, Int) {
    let result = try inspect(example)
    return (result.artifact, result.masks.count)
  }

  static func inspect(_ example: Example) throws -> (
    artifact: Artifact, masks: [Range<Int>], maskRules: [[String]]
  ) {
    let registry = DetectorRegistry.builtIn
    let artifact: Artifact
    let masks: [Range<Int>]
    let ids: [[String]]
    if let calendar = example.calendar {
      let result = try calendar.annotatedFixture()
      let feed = result.feed
      let bytes = Data(feed.utf8)
      guard !feed.contains("X7K2PQ"), !feed.contains("632951"), !feed.contains("4829"),
        !feed.contains("DESCRIPTION:"), !feed.contains("ATTENDEE:"),
        feed.hasSuffix("END:VCALENDAR\r\n")
      else { throw PublicationError.invalidContent }
      // Locate the fixed markers after iCalendar escaping and line folding.
      var ranges: [Range<Int>] = []
      let marker = Data("•••".utf8)
      var start = bytes.startIndex
      while let range = bytes.range(of: marker, in: start..<bytes.endIndex) {
        ranges.append(range)
        start = range.upperBound
      }
      switch calendar {
      case .agenda:
        guard ranges.count == 2 else { throw PublicationError.invalidContent }
      case .availability:
        guard !feed.contains("SUMMARY:"), !feed.contains("UA123"), ranges.isEmpty
        else { throw PublicationError.invalidContent }
      }
      artifact = Artifact(bytes: bytes, fileType: .ics)
      masks = ranges
      ids = result.detectorIDs
    } else {
      let result = try registry.scrub(example.text)
      let expected = example == .dinner ? 0 : 1
      guard result.masks.count == expected, !result.text.contains("X7K2PQ") else {
        throw PublicationError.invalidContent
      }
      artifact = Artifact(bytes: Data(result.text.utf8))
      masks = result.masks
      ids = result.detectorIDs
    }
    guard masks.count == ids.count else { throw PublicationError.invalidContent }
    let versions = try ids.map { group in
      guard !group.isEmpty else { throw PublicationError.invalidContent }
      return try group.map { id in
        guard let entry = registry.entries.first(where: { $0.id == id }) else {
          throw PublicationError.invalidContent
        }
        return entry.version
      }
    }
    return (artifact, masks, versions)
  }
}
