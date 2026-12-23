/// A single arrival and the resulting decision for that key in a fictional replay.
public struct ReplayStep: Codable, Sendable, Identifiable, Equatable {
  public let number: Int
  public let key: String
  public let event: String
  public let decision: ReconciliationDecision
  public let explanation: String
  public let acknowledged: Bool
  public var id: Int { number }
}

/// Scripted deliveries exercise the same reconciliation logic without performing I/O.
public enum ReplayScenario: String, CaseIterable, Codable, Sendable {
  case lateAck = "late-ack"
  case lostReceipt = "lost-receipt"
  case partial
  case deleteEdit = "delete-edit"
  case staleCursor = "stale-cursor"
  case unmanaged

  public var title: String {
    switch self {
    case .lateAck: "Late acknowledgment after an edit"
    case .lostReceipt: "Lost receipt after a crash"
    case .partial: "Partial delivery across two keys"
    case .deleteEdit: "Deletion versus an edit"
    case .staleCursor: "Expired sync cursor"
    case .unmanaged: "Unfamiliar destination file"
    }
  }

  public func replay() -> [ReplayStep] {
    let script = self.script
    var states = script.intents
    return script.arrivals.enumerated().map { offset, arrival in
      let (key, event, fact) = arrival
      guard var state = states[key] else {
        preconditionFailure("Fixture lacks an intent for \(key)")
      }
      state.record(fact)
      states[key] = state
      let resolution = state.resolution
      return ReplayStep(
        number: offset + 1, key: key, event: event,
        decision: resolution.decision, explanation: resolution.explanation,
        acknowledged: state.acknowledged)
    }
  }

  public var final: [ReplayStep] {
    Dictionary(replay().map { ($0.key, $0) }, uniquingKeysWith: { _, latest in latest })
      .values.sorted { $0.key < $1.key }
  }

  private typealias Arrival = (String, String, Reconciliation.Evidence)

  private var script: (intents: [String: Reconciliation], arrivals: [Arrival]) {
    let update = Reconciliation(base: .value("A"), desired: .value("B"))
    let initial: Reconciliation.Evidence = .read(
      round: 1, result: .value("A"), afterSubmission: false)
    let readB: Reconciliation.Evidence = .read(round: 2, result: .value("B"), afterSubmission: true)
    let readC: Reconciliation.Evidence = .read(round: 2, result: .value("C"), afterSubmission: true)
    let start: [Arrival] = [
      ("feed", "Observed A, proposed B", initial),
      ("feed", "Sent B", .submitted),
    ]
    switch self {
    case .lateAck:
      return (
        ["feed": update],
        start + [
          ("feed", "Reply timed out", .timeout),
          ("feed", "Read back a collaborator’s revision C", readC),
          ("feed", "Late acknowledgment for B", .accepted),
          ("feed", "Duplicate acknowledgment for B", .accepted),
        ]
      )
    case .lostReceipt:
      return (
        ["feed": update],
        start + [
          ("feed", "Restarted without a receipt", .timeout),
          ("feed", "Read back B", readB),
        ]
      )
    case .partial:
      return (
        ["feed": update, "agenda": update],
        start + [
          ("agenda", "Observed A, proposed B", initial),
          ("agenda", "Sent B", .submitted),
          ("feed", "Received acknowledgment for B", .accepted),
          ("agenda", "Reply timed out", .timeout),
          ("feed", "Read back B", readB),
          ("agenda", "Read back a collaborator’s revision C", readC),
        ]
      )
    case .deleteEdit:
      return (
        ["feed": Reconciliation(base: .value("A"), desired: .absent)],
        [
          ("feed", "Proposed removing A", initial),
          (
            "feed", "A collaborator changed A to C",
            .read(round: 2, result: .value("C"), afterSubmission: false)
          ),
        ]
      )
    case .staleCursor:
      return (
        ["feed": update],
        [
          ("feed", "Observed A, proposed B", initial),
          (
            "feed", "Cursor expired during refresh",
            .read(round: 2, result: nil, afterSubmission: false)
          ),
          ("feed", "Delayed result from the first read", initial),
        ]
      )
    case .unmanaged:
      return (
        ["feed": Reconciliation(base: nil, desired: .value("B"))],
        [
          ("feed", "Found A without a common baseline", initial)
        ]
      )
    }
  }
}
