import Foundation
import Testing

@testable import Scrubbing

@Test func multipleMasks() {
  let input = "🍎 Cafe\u{301} · Confirmation X7K2PQ, Booking reference: ABC123!"
  let result = BookingReference.scrub(input)
  #expect(result.text == "🍎 Cafe\u{301} · Confirmation •••, Booking reference: •••!")
  #expect(result.masks.count == 2)
  for region in result.masks {
    #expect(String(decoding: Array(result.text.utf8)[region], as: UTF8.self) == "•••")
  }
  #expect(BookingReference.scrub(result.text).text == result.text)
}

@Test(arguments: [
  "Flight UA123", "Confirmation TEST01", "Confirmation ABC1234",
  "Confirmation 123456", "Confirmation ABCDEF", "X7K2PQ",
])
func keepNonmatches(_ input: String) {
  let result = BookingReference.scrub(input)
  #expect(result.text == input)
  #expect(result.masks.isEmpty)
}

@Suite struct RuleWorkbenchTests {
  @Test func inspectorExamples() throws {
    let report = try BookingReference.rule.evaluate()
    #expect(report.passed)
    #expect(report.cases.count == 7)
    #expect(report.cases.first?.actual == "X7K2PQ")
    #expect(report.cases.first?.masked == "Flight UA123 · Confirmation •••")
    let roundtrip = try JSONDecoder().decode(
      DetectorRule.self, from: JSONEncoder().encode(report.rule))
    #expect(try roundtrip.evaluate() == report)
  }

  @Test func changingParametersOnlyAffectsDraft() throws {
    var draft = BookingReference.rule
    draft.requireDigit = false
    draft.requireLetter = false
    draft.excludedPrefix = ""
    let result = try draft.evaluate()
    #expect(!result.passed)
    #expect(result.cases.filter { !$0.passed }.map(\.actual) == ["TEST01", "123456", "ABCDEF"])
    draft.before = ["Reservation"]
    draft.length = 4
    let preview = try draft.scrub("Reservation: AB12 · Confirmation ABC123")
    #expect(preview.text == "Reservation: ••• · Confirmation ABC123")
    #expect(try BookingReference.rule.evaluate().passed)
  }

  @Test(arguments: [Int.min, 0, 33, Int.max])
  func invalidLengths(length: Int) {
    var draft = BookingReference.rule
    draft.length = length
    #expect(throws: DetectorError.invalidLength) { try draft.evaluate() }
  }

  @Test(arguments: ["^ABC", "A(B)*", "🧪", "a", String(repeating: "1", count: 33)])
  func invalidPrefixes(prefix: String) {
    var draft = BookingReference.rule
    draft.excludedPrefix = prefix
    #expect(throws: DetectorError.invalidPrefix) { try draft.evaluate() }
  }

  @Test func invalidContext() {
    var draft = BookingReference.rule
    for labels in [
      [], [""], [".*"], ["Confirmation "], [String(repeating: "A", count: 65)],
      Array(repeating: "Code", count: 9),
    ] {
      draft.before = labels
      #expect(throws: DetectorError.invalidContext) { try draft.evaluate() }
    }
  }

  @Test func inputBudget() throws {
    let input = String(repeating: "🧪", count: 16_384)
    #expect(try BookingReference.rule.scrub(input).text == input)
    #expect(throws: DetectorError.inputLimit) { try BookingReference.rule.scrub(input + "!") }
    #expect(BookingReference.scrub(input + "!").text == "•••")
  }

  @Test func matchBudget() throws {
    let match = "Confirmation ABC123 "
    let input = String(repeating: match, count: 256)
    #expect(try BookingReference.rule.scrub(input).masks.count == 256)
    #expect(throws: DetectorError.matchLimit) { try BookingReference.rule.scrub(input + match) }
    #expect(BookingReference.scrub(input + match).text == "•••")
  }

  @Test func separatorsAndEndBoundary() throws {
    let input = "Booking reference ::  ABC123. Confirmation ABC123a / Confirmation:XYZ789"
    let masked = try BookingReference.rule.scrub(input)
    #expect(masked.text == "Booking reference ::  •••. Confirmation ABC123a / Confirmation:•••")
  }
}

@Suite struct DetectorRegistryTests {
  @Test func metadataAndCases() throws {
    let registry = DetectorRegistry.builtIn
    #expect(registry.version == "travel.confirmation@1 + meeting.passcode@1")
    #expect(registry.entries.first?.rule == BookingReference.rule)
    for entry in registry.entries {
      let report = try entry.rule.evaluate()
      #expect(report.passed)
      #expect(report.cases.contains { !$0.expected.isEmpty })
      #expect(report.cases.contains { $0.expected.isEmpty })
      let metadata = try JSONEncoder().encode(entry)
      let object = try #require(JSONSerialization.jsonObject(with: metadata) as? [String: Any])
      #expect(Set(object.keys) == ["id", "name", "version", "rule"])
      #expect(object["id"] as? String == entry.id)
      #expect(object["version"] as? String == entry.version)
    }
  }

  @Test func orderedMasksAreRelativeToScrubbedBytes() throws {
    let text = "🎶 Meeting passcode 632951 · Confirmation A123BC, Passcode: 321456"
    let result = try DetectorRegistry.builtIn.scrub(text)
    #expect(result.text == "🎶 Meeting passcode ••• · Confirmation •••, Passcode: •••")
    #expect(
      result.detectorIDs == [["meeting.passcode"], ["travel.confirmation"], ["meeting.passcode"]])
    #expect(result.detectorIDs.count == result.masks.count)
    for mask in result.masks {
      #expect(Array(result.text.utf8)[mask].elementsEqual("•••".utf8))
    }
    #expect(try DetectorRegistry.builtIn.scrub(result.text).masks.isEmpty)
  }

  @Test func overlappingRulesShareOneMask() throws {
    var extra = RegisteredDetector.meeting.rule
    extra.before = ["Confirmation"]
    let entry = RegisteredDetector(name: "Alternate", revision: 2, rule: extra, examples: [])
    let forward = DetectorRegistry(entries: [.booking, entry])
    let reverse = DetectorRegistry(entries: [entry, .booking])
    let text = "Confirmation ABC123"
    let result = try forward.scrub(text)
    #expect(result == (try reverse.scrub(text)))
    #expect(result.text == "Confirmation •••")
    #expect(result.detectorIDs == [["meeting.passcode", "travel.confirmation"]])
    #expect(result.masks.count == 1)
  }

  @Test func scanBudgetIsShared() throws {
    let registry = DetectorRegistry.builtIn
    let atLimit = String(repeating: "Confirmation ABC123 Passcode 123456 ", count: 128)
    #expect(try registry.scrub(atLimit).masks.count == 256)
    #expect(throws: DetectorError.matchLimit) { try registry.scrub(atLimit + "Passcode 654321") }
    #expect(throws: DetectorError.inputLimit) {
      try registry.scrub(String(repeating: "x", count: 65_537))
    }
  }

  @Test func invalidProfileCannotReturnPartialResults() throws {
    for entries: [RegisteredDetector] in [
      [], [.booking, .booking], Array(repeating: .meeting, count: 17),
    ] {
      #expect(throws: DetectorError.invalidRegistry) {
        try DetectorRegistry(entries: entries).scrub("Confirmation ABC123")
      }
    }
    var invalid = RegisteredDetector.meeting.rule
    invalid.before = []
    let bad = RegisteredDetector(name: "Invalid", revision: 2, rule: invalid, examples: [])
    #expect(throws: DetectorError.invalidContext) {
      try DetectorRegistry(entries: [.booking, bad]).scrub("Confirmation ABC123")
    }
  }
}
