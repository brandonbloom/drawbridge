import Foundation
import Scrubbing

public enum CalendarView: String, CaseIterable, Codable, Sendable {
  case agenda, availability

  /// Unmasked synthetic titles for the local comparison pane.
  public var sourcePreview: String {
    guard let events = try? CalendarSnapshot.sample.occurrences() else {
      return "Incomplete calendar coverage"
    }
    return events.map { event in
      "\(event.period.lowerBound.ical) – \(event.period.upperBound.ical) · \(event.title)"
    }.joined(separator: "\n")
  }

  /// Expand synthetic local schedules and render UTC occurrences.
  public func fixture() throws -> String {
    try annotatedFixture().feed
  }

  func render(_ snapshot: CalendarSnapshot) throws -> String {
    try annotated(snapshot).feed
  }

  /// Detector IDs follow the emitted masks in serialized event order.
  public func annotatedFixture() throws -> (feed: String, detectorIDs: [[String]]) {
    try annotated(.sample)
  }

  private func annotated(_ snapshot: CalendarSnapshot) throws -> (
    feed: String, detectorIDs: [[String]]
  ) {
    var detectorIDs: [[String]] = []
    guard snapshot.complete else { throw CalendarError.incompleteCoverage }
    guard !snapshot.window.isEmpty else { throw CalendarError.invalidInterval }
    var lines = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Drawbridge//Fixtures//EN"]
    let events = try snapshot.occurrences()
    guard events.allSatisfy({ !$0.period.isEmpty }) else { throw CalendarError.invalidInterval }
    let visible = events.filter { $0.period.overlaps(snapshot.window) }
      .sorted {
        if $0.period.lowerBound == $1.period.lowerBound {
          return $0.agendaID.uuidString < $1.agendaID.uuidString
        }
        return $0.period.lowerBound < $1.period.lowerBound
      }
    switch self {
    case .agenda:
      var used = Set<UUID>()
      for event in visible {
        guard used.insert(event.agendaID).inserted else { throw CalendarError.duplicateID }
        let result = try DetectorRegistry.builtIn.scrub(event.title)
        detectorIDs += result.detectorIDs
        let title = result.text
        lines += [
          "BEGIN:VEVENT", "UID:\(event.agendaID.uuidString)", "DTSTAMP:\(snapshot.stamp.ical)",
          "DTSTART:\(event.period.lowerBound.ical)", "DTEND:\(event.period.upperBound.ical)",
          "SUMMARY:\(try ICalendar.text(title))", "END:VEVENT",
        ]
      }
    case .availability:
      lines += [
        "BEGIN:VFREEBUSY", "UID:\(snapshot.availabilityID.uuidString)",
        "DTSTAMP:\(snapshot.stamp.ical)", "DTSTART:\(snapshot.window.lowerBound.ical)",
        "DTEND:\(snapshot.window.upperBound.ical)",
      ]
      // Advance the end of the busy union. Each gap is free, including either edge.
      var cursor = snapshot.window.lowerBound
      for event in visible {
        let busy = event.period.clamped(to: snapshot.window)
        if cursor < busy.lowerBound {
          lines.append(ICalendar.free(cursor..<busy.lowerBound))
        }
        cursor = max(cursor, busy.upperBound)
      }
      if cursor < snapshot.window.upperBound {
        lines.append(ICalendar.free(cursor..<snapshot.window.upperBound))
      }
      lines.append("END:VFREEBUSY")
    }
    lines.append("END:VCALENDAR")
    return (lines.map(ICalendar.fold).joined(separator: "\r\n") + "\r\n", detectorIDs)
  }
}

enum CalendarError: Error {
  case incompleteCoverage, invalidInterval, invalidLocalTime, duplicateID, invalidText
}

struct CalendarSnapshot {
  struct Event {
    // A fixed publication identity for the agenda audience, independent of private fields.
    let agendaID: UUID
    var period: Range<Date>
    var title: String
    var notes: String
    var cancelled = false
  }

  var complete: Bool
  var window: Range<Date>
  let stamp: Date
  let availabilityID: UUID
  var events: [Event]
  var series: [DailySeries] = []

  func occurrences() throws -> [Event] {
    try events.filter { !$0.cancelled } + series.flatMap { try $0.occurrences() }
  }

  static let sample: Self = {
    let day = Date(timeIntervalSince1970: 1_772_841_600)  // 2026-03-07 00:00 UTC
    func at(_ hour: Int, _ minute: Int = 0) -> Date {
      day.addingTimeInterval(Double(hour * 3600 + minute * 60))
    }
    return Self(
      complete: true, window: at(13)..<at(72 + 18), stamp: at(12),
      availabilityID: UUID(uuidString: "BD5853D7-BE51-4957-A7D9-4AED5D9CAA8D")!,
      events: [
        Event(
          agendaID: UUID(uuidString: "57D259A1-006C-4707-A25F-1FBD89E2599A")!,
          period: at(14)..<at(15), title: "Flight UA123 · Confirmation X7K2PQ",
          notes: "Fictional entry code 4829"),
        Event(
          agendaID: UUID(uuidString: "BEF50975-244C-43D4-B786-06525D437AC7")!,
          period: at(14, 15)..<at(14, 45), title: "Check in, gate B",
          notes: "Fictional private reminder"),
      ],
      series: [
        DailySeries(
          timeZone: TimeZone(identifier: "America/New_York")!,
          firstDay: DateComponents(year: 2026, month: 3, day: 7), hour: 11,
          durationMinutes: 30, title: "Studio practice",
          slots: [
            .init(agendaID: UUID(uuidString: "2F3A0F4F-DDDB-4116-9ED8-DCC40232D453")!),
            .init(agendaID: UUID(uuidString: "DB8C7317-AF14-4627-A259-4A84F01A83D6")!),
            .init(
              agendaID: UUID(uuidString: "79F0635E-B395-41B0-B6FC-6AAB6A4A9AB3")!,
              change: .moved(start: at(48 + 17), title: "Studio practice · Meeting passcode 632951")
            ),
            .init(
              agendaID: UUID(uuidString: "4F10212C-0D9E-4A93-9A61-1E543BE8095E")!,
              change: .cancelled),
          ])
      ])
  }()
}
