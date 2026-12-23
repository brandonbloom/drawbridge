import Foundation
import Scrubbing
import Testing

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
