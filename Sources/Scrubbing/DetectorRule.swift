import Foundation

public enum DetectorError: LocalizedError, Equatable {
  case invalidRegistry, invalidLength, invalidPrefix, invalidContext, inputLimit, matchLimit

  public var errorDescription: String? {
    switch self {
    case .invalidRegistry: "Choose a valid detector profile."
    case .invalidLength: "Choose a length from 1 to 32."
    case .invalidPrefix: "Use up to 32 uppercase ASCII letters or digits in the excluded prefix."
    case .invalidContext:
      "Use one to eight literal labels of up to 64 ASCII letters, digits or spaces."
    case .inputLimit: "The text exceeds the 64 KiB scan limit."
    case .matchLimit: "The text exceeds the 256-match limit."
    }
  }
}

/// A small pattern language for fixed-width, uppercase ASCII alphanumeric codes.
/// Context labels are literal strings. User-supplied regular expressions are never executed.
public struct DetectorRule: Codable, Equatable, Sendable {
  public let id: String
  public var before: [String]
  public var length: Int
  public var requireDigit: Bool
  public var requireLetter: Bool
  public var excludedPrefix: String
  public var after: String { #"\z|[^0-9A-Za-z]"# }

  private func validate() throws {
    guard (1...32).contains(length) else { throw DetectorError.invalidLength }
    guard excludedPrefix.utf8.count <= 32, excludedPrefix.utf8.allSatisfy(\.isCodeByte) else {
      throw DetectorError.invalidPrefix
    }
    guard (1...8).contains(before.count),
      before.allSatisfy({ label in
        (1...64).contains(label.utf8.count) && label.utf8.last != 32
          && label.utf8.allSatisfy { $0 == 32 || $0.isASCIIAlphanumeric }
      })
    else { throw DetectorError.invalidContext }
  }

  /// Find spans in the original input. No partial results escape a failed scan.
  func find(in input: [UInt8], budget: Int = ScrubbedText.matchLimit) throws -> [Range<Int>] {
    try validate()
    guard input.count <= ScrubbedText.inputLimit else { throw DetectorError.inputLimit }
    let labels = before.map { Array($0.utf8) }
    var matches: [Range<Int>] = []
    var index = 0
    // Visit each run of spaces and colons once, even if the candidate fails.
    while index < input.count {
      guard input[index].isSeparator else {
        index += 1
        continue
      }
      let separator = index
      repeat { index += 1 } while index < input.count && input[index].isSeparator
      let end = index + length
      guard end <= input.count,
        end == input.count || !input[end].isASCIIAlphanumeric,
        labels.contains(where: { input[..<separator].suffix($0.count).elementsEqual($0) })
      else { continue }
      let code = input[index..<end]
      guard code.allSatisfy(\.isCodeByte),
        !requireDigit || code.contains(where: \.isDigit),
        !requireLetter || code.contains(where: \.isUppercase),
        excludedPrefix.isEmpty || !code.starts(with: excludedPrefix.utf8)
      else { continue }
      guard matches.count < budget else { throw DetectorError.matchLimit }
      matches.append(index..<end)
      index = end
    }
    return matches
  }

  public func scrub(_ input: String) throws -> ScrubbedText {
    try ScrubbedText.scan(input, rules: [self])
  }
}

extension UInt8 {
  fileprivate var isDigit: Bool { (48...57).contains(self) }
  fileprivate var isUppercase: Bool { (65...90).contains(self) }
  fileprivate var isCodeByte: Bool { isDigit || isUppercase }
  fileprivate var isASCIIAlphanumeric: Bool { isCodeByte || (97...122).contains(self) }
  fileprivate var isSeparator: Bool { self == 32 || self == 58 }
}

/// Regions point into the scrubbed UTF-8 bytes. No original spans are retained.
public struct ScrubbedText: Sendable, Equatable {
  public let text: String
  public let masks: [Range<Int>]

  /// Sorted IDs of all detectors contributing to each output mask, in mask order.
  public let detectorIDs: [[String]]

  static let matchLimit = 256
  static let inputLimit = 65_536
  typealias Finding = (span: Range<Int>, id: String)

  static func scan(_ input: String, rules: [DetectorRule]) throws -> Self {
    guard input.utf8.count <= inputLimit else { throw DetectorError.inputLimit }
    let bytes = Array(input.utf8)
    var findings: [Finding] = []
    for rule in rules {
      let spans = try rule.find(in: bytes, budget: matchLimit - findings.count)
      findings += spans.map { ($0, rule.id) }
    }
    findings.sort { $0.span.lowerBound < $1.span.lowerBound }
    return mask(bytes, at: findings)
  }

  /// Merge overlapping findings before substitution. Adjacent masks stay distinct.
  static func mask(_ input: [UInt8], at findings: [Finding]) -> Self {
    var output: [UInt8] = []
    var regions: [Range<Int>] = []
    var detectors: [Set<String>] = []
    var cursor = 0
    for (span, id) in findings {
      if span.lowerBound < cursor {
        detectors[detectors.count - 1].insert(id)
        cursor = max(cursor, span.upperBound)
        continue
      }
      output.append(contentsOf: input[cursor..<span.lowerBound])
      let start = output.count
      output.append(contentsOf: "•••".utf8)
      regions.append(start..<output.count)
      detectors.append([id])
      cursor = span.upperBound
    }
    output.append(contentsOf: input[cursor...])
    return Self(
      text: String(decoding: output, as: UTF8.self), masks: regions,
      detectorIDs: detectors.map { $0.sorted() })
  }
}
