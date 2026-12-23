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
