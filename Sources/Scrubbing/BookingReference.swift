import Foundation

/// Regions point into the scrubbed UTF-8 bytes. No original spans are retained.
public struct ScrubbedText: Sendable, Equatable {
  public let text: String
  public let masks: [Range<Int>]
}

/// A narrow built-in detector matching the example rule in RULES.md.
public enum BookingReference {
  public static let version = "travel.confirmation@1"

  public static func scrub(_ input: String) -> ScrubbedText {
    let pattern = /(?:Confirmation|Booking reference)[: ]+([A-Z0-9]{6})(?![A-Za-z0-9])/
    var output = ""
    var cursor = input.startIndex
    var regions: [Range<Int>] = []
    for match in input.matches(of: pattern) {
      let code = match.output.1
      guard code.contains(where: \.isNumber), code.contains(where: \.isLetter),
        !code.hasPrefix("TEST")
      else { continue }
      output += input[cursor..<code.startIndex]
      let start = output.utf8.count
      output += "•••"
      regions.append(start..<output.utf8.count)
      cursor = code.endIndex
    }
    output += input[cursor...]
    return ScrubbedText(text: output, masks: regions)
  }
}
