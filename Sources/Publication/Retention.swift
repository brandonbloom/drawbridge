import Foundation

/// One review row or one unit of live synchronization state. IDs must be unique
/// within the store. Scope keys by remote and charge shared bytes only once.
public struct RetentionEntry: Sendable {
  public let id: Int
  public let key: String
  public let recordedAt: Date
  public let metadataBytes: Int
  public let payloadBytes: Int
  public let required: Bool

  public init(
    id: Int, key: String, recordedAt: Date, metadataBytes: Int, payloadBytes: Int,
    required: Bool = false
  ) {
    self.id = id
    self.key = key
    self.recordedAt = recordedAt
    self.metadataBytes = metadataBytes
    self.payloadBytes = payloadBytes
    self.required = required
  }
}

/// Disjoint lists of row IDs. Keep required state even when it exceeds the budget.
public struct RetentionPlan: Codable, Equatable, Sendable {
  public let keep: [Int]
  public let metadataOnly: [Int]
  public let remove: [Int]
  public let retainedBytes: Int
  public let overBudget: Bool
}

public enum Retention {
  private static let day: TimeInterval = 86_400
  private static let reviewWindow = 30 * day
  private static let expiry = 120 * day

  /// Keep protected state first, then recent reviews, then older checkpoints.
  /// Age uses local recording time and elapsed days, independent of time zone.
  public static func plan(_ entries: [RetentionEntry], now: Date, byteLimit: Int) -> RetentionPlan {
    let newest = entries.sorted {
      if $0.recordedAt == $1.recordedAt { return $0.id > $1.id }
      return $0.recordedAt > $1.recordedAt
    }
    let limit = max(0, byteLimit)
    var retained = 0
    var overflow = false
    var keep: [Int] = []
    var metadata: [Int] = []
    var remove: [Int] = []

    for entry in newest where entry.required {
      for bytes in [entry.metadataBytes, entry.payloadBytes] {
        let sum = retained.addingReportingOverflow(max(0, bytes))
        overflow = overflow || sum.overflow
        retained = sum.overflow ? .max : sum.partialValue
      }
      keep.append(entry.id)
    }

    let overBudget = overflow || retained > limit
    let checkpoints = checkpointIDs(newest, now: now)
    for entry in newest where !entry.required {
      let recent = now.timeIntervalSince(entry.recordedAt) < reviewWindow
      let size = max(0, entry.metadataBytes)
      guard !overBudget, recent || checkpoints.contains(entry.id), size <= limit - retained else {
        remove.append(entry.id)
        continue
      }
      retained += size
      let payload = max(0, entry.payloadBytes)
      if recent && payload <= limit - retained {
        keep.append(entry.id)
        retained += payload
      } else {
        metadata.append(entry.id)
      }
    }

    return RetentionPlan(
      keep: keep.sorted(), metadataOnly: metadata.sorted(), remove: remove.sorted(),
      retainedBytes: retained, overBudget: overBudget)
  }

  /// Keep the eight newest older entries per key and the oldest representative
  /// of each doubling age band. This preserves distant context for bursty keys.
  private static func checkpointIDs(_ newest: [RetentionEntry], now: Date) -> Set<Int> {
    var counts: [String: Int] = [:]
    var bands: [String: [Int: Int]] = [:]
    var selected: Set<Int> = []
    for entry in newest where !entry.required {
      let age = now.timeIntervalSince(entry.recordedAt)
      guard age >= reviewWindow && age < expiry else { continue }
      if counts[entry.key, default: 0] < 8 { selected.insert(entry.id) }
      counts[entry.key, default: 0] += 1
      let band = age < 2 * reviewWindow ? 0 : 1
      bands[entry.key, default: [:]][band] = entry.id
    }
    for representatives in bands.values {
      selected.formUnion(representatives.values)
    }
    return selected
  }

  /// A fixed 150-day sample with frequent feed edits, sparse agenda edits
  /// and an old deletion marker that still prevents resurrection.
  public static func preview(byteLimit: Int = 4096) -> RetentionPlan {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let ages = [
      0, 1, 3, 14, 29, 30, 32, 35, 36, 39, 40, 41, 48, 51, 53, 59, 60, 67, 94, 119, 120, 150,
    ]
    var entries = ages.enumerated().map { offset, age in
      RetentionEntry(
        id: offset + 1, key: "feed", recordedAt: now.addingTimeInterval(-Double(age) * day),
        metadataBytes: 64, payloadBytes: 384)
    }
    entries.append(
      RetentionEntry(
        id: 23, key: "agenda", recordedAt: now.addingTimeInterval(-87 * day),
        metadataBytes: 64, payloadBytes: 256))
    entries.append(
      RetentionEntry(
        id: 24, key: "agenda", recordedAt: now.addingTimeInterval(-150 * day),
        metadataBytes: 80, payloadBytes: 0, required: true))
    return plan(entries, now: now, byteLimit: byteLimit)
  }
}
