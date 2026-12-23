import Foundation

extension Date {
  var ical: String {
    formatted(.iso8601.dateSeparator(.omitted).timeSeparator(.omitted))
  }
}

enum ICalendar {
  static func free(_ period: Range<Date>) -> String {
    "FREEBUSY;FBTYPE=FREE:\(period.lowerBound.ical)/\(period.upperBound.ical)"
  }

  /// Escape iCalendar TEXT after masking, before folding.
  static func text(_ value: String) throws -> String {
    var escaped = ""
    for scalar in value.replacingOccurrences(of: "\r\n", with: "\n").unicodeScalars {
      switch scalar {
      case "\r", "\n": escaped += "\\n"
      case "\\", ",", ";": escaped += "\\" + String(scalar)
      case "\t": escaped += "\t"
      default:
        guard scalar.value >= 32 && scalar.value != 127 else { throw CalendarError.invalidText }
        escaped.unicodeScalars.append(scalar)
      }
    }
    return escaped
  }

  /// Each physical line has at most 75 octets, including the continuation space.
  static func fold(_ line: String) -> String {
    var result = ""
    var count = 0
    for scalar in line.unicodeScalars {
      let width = scalar.utf8.count
      if count + width > 75 {
        result += "\r\n "
        count = 1
      }
      result.unicodeScalars.append(scalar)
      count += width
    }
    return result
  }
}
