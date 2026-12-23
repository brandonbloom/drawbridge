import Foundation
import Publication
import Testing

struct RetentionTests {
  private let now = Date(timeIntervalSince1970: 1_800_000_000)
  private let day: TimeInterval = 86_400

  private func row(
    _ id: Int, days: Double, key: String = "feed", required: Bool = false,
    metadata: Int = 10, payload: Int = 90
  ) -> RetentionEntry {
    RetentionEntry(
      id: id, key: key, recordedAt: now.addingTimeInterval(-days * day),
      metadataBytes: metadata, payloadBytes: payload, required: required)
  }

  @Test func elapsedAgeBoundaries() {
    let data = [
      row(1, days: -1), row(2, days: 29.999), row(3, days: 30), row(4, days: 119.999),
      row(5, days: 120), row(6, days: 365, required: true),
    ]
    let result = Retention.plan(data, now: now, byteLimit: 1000)
    #expect(result.keep == [1, 2, 6])
    #expect(result.metadataOnly == [3, 4])
    #expect(result.remove == [5])
    #expect(result.retainedBytes == 320)
    #expect(!result.overBudget)
    let later = Retention.plan(data, now: now.addingTimeInterval(130 * day), byteLimit: 1000)
    #expect(later.keep == [6])
    #expect(later.remove == [1, 2, 3, 4, 5])
  }

  @Test func thinningIsIndependentPerKey() {
    var data = (1...11).map { row($0, days: Double($0 + 30)) }
    data += [
      row(12, days: 59.99), row(13, days: 60), row(14, days: 119),
      row(15, days: 109, key: "sparse"), row(16, days: 180, key: "sparse"),
    ]
    let result = Retention.plan(data, now: now, byteLimit: 4096)
    #expect(result.keep.isEmpty)
    #expect(result.metadataOnly == [1, 2, 3, 4, 5, 6, 7, 8, 12, 14, 15])
    #expect(result.remove == [9, 10, 11, 13, 16])
    #expect(Retention.plan(data.reversed(), now: now, byteLimit: 4096) == result)
  }

  @Test func budgetPrioritizesProtectedAndRecentData() {
    let data = [
      row(1, days: 0), row(2, days: 0), row(3, days: 0), row(4, days: 185, required: true),
    ]
    let result = Retention.plan(data, now: now, byteLimit: 210)
    #expect(result.keep == [3, 4])
    #expect(result.metadataOnly == [2])
    #expect(result.remove == [1])
    #expect(result.retainedBytes == 210)
    #expect(!result.overBudget)
    #expect(Retention.plan(data.reversed(), now: now, byteLimit: 210) == result)

    let exceeded = Retention.plan(data, now: now, byteLimit: 99)
    #expect(exceeded.keep == [4])
    #expect(exceeded.metadataOnly.isEmpty)
    #expect(exceeded.remove == [1, 2, 3])
    #expect(exceeded.retainedBytes == 100)
    #expect(exceeded.overBudget)
  }

  @Test func requiredStateCannotOverflowTheCounter() {
    let data = [row(1, days: 5, required: true, metadata: Int.max), row(2, days: 2)]
    let result = Retention.plan(data, now: now, byteLimit: Int.max)
    #expect(result.keep == [1])
    #expect(result.remove == [2])
    #expect(result.overBudget)
  }

  @Test func scriptedPreviewIsBoundedAndExhaustive() {
    let result = Retention.preview()
    #expect(result.keep == [1, 2, 3, 4, 5, 24])
    #expect(result.metadataOnly == [6, 7, 8, 9, 10, 11, 12, 13, 16, 20, 23])
    #expect(result.retainedBytes == 3024)
    for limit in [0, 79, 80, 160, 500, 1024, 4096] {
      let sample = Retention.preview(byteLimit: limit)
      #expect(sample.keep.contains(24))
      #expect(sample.overBudget == (limit < 80))
      #expect(sample.retainedBytes <= max(80, limit))
      #expect((sample.keep + sample.metadataOnly + sample.remove).sorted() == Array(1...24))
    }
  }
}
