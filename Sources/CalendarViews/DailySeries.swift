import Foundation

/// A finite local schedule. Each slot keeps its publication identity across edits.
struct DailySeries {
  enum Change {
    case scheduled
    case moved(start: Date, title: String)
    case cancelled
  }

  struct Slot {
    let agendaID: UUID
    var change: Change = .scheduled
  }

  var timeZone: TimeZone
  var firstDay: DateComponents
  var hour: Int
  var minute = 0
  var durationMinutes: Int
  let title: String
  var slots: [Slot]

  func occurrences() throws -> [CalendarSnapshot.Event] {
    // Count civil dates independently of DST, then resolve each wall clock in its own zone.
    var civil = Calendar(identifier: .gregorian)
    civil.timeZone = .gmt
    var local = Calendar(identifier: .gregorian)
    local.timeZone = timeZone
    guard firstDay.isValidDate(in: civil), let first = civil.date(from: firstDay),
      durationMinutes > 0
    else { throw CalendarError.invalidInterval }

    return try slots.enumerated().compactMap { offset, slot in
      let start: Date
      let summary: String
      switch slot.change {
      case .cancelled:
        return nil
      case .moved(let replacement, let newTitle):
        start = replacement
        summary = newTitle
      case .scheduled:
        guard let day = civil.date(byAdding: .day, value: offset, to: first) else {
          throw CalendarError.invalidInterval
        }
        var clock = civil.dateComponents([.year, .month, .day], from: day)
        clock.hour = hour
        clock.minute = minute
        // A gap or an ambiguous hour could produce false availability. Require a
        // concrete replacement instant for that slot instead of guessing.
        let anchor = day.addingTimeInterval(-86400)
        guard
          let instant = local.nextDate(
            after: anchor, matching: clock, matchingPolicy: .strict, repeatedTimePolicy: .first),
          instant
            == local.nextDate(
              after: anchor, matching: clock, matchingPolicy: .strict, repeatedTimePolicy: .last)
        else { throw CalendarError.invalidLocalTime }
        start = instant
        summary = title
      }
      return CalendarSnapshot.Event(
        agendaID: slot.agendaID,
        period: start..<start.addingTimeInterval(Double(durationMinutes) * 60),
        title: summary, notes: "")
    }
  }
}
