/// An advisory next step. A proposed write still requires a validated, approved plan.
public enum ReconciliationDecision: String, Codable, Sendable {
  case hold, converged, publish, remove, externalEdit, conflict, adopt, rescan
}

/// A confirmed absence is different from missing evidence or an incomplete listing.
public enum ResourceState: Hashable, Codable, Sendable {
  case value(String)
  case absent
}

/// One planned revision of one key on one remote. Start a fresh scope for a new
/// intent. Evidence from other operations is routed to its own scope by the caller.
public struct Reconciliation: Sendable {
  public enum Evidence: Hashable, Sendable {
    case submitted
    case timeout
    case accepted
    /// Round numbers order serialized local read attempts, never provider validators
    /// or wall clocks. A nil result records incomplete coverage or a stale cursor.
    case read(round: Int, result: ResourceState?, afterSubmission: Bool)
  }

  public struct Resolution: Equatable, Sendable {
    public let decision: ReconciliationDecision
    public let explanation: String

    init(_ decision: ReconciliationDecision, _ explanation: String) {
      self.decision = decision
      self.explanation = explanation
    }
  }

  public let base: ResourceState?
  public let desired: ResourceState
  private var evidence: Set<Evidence> = []

  public init(base: ResourceState?, desired: ResourceState) {
    self.base = base
    self.desired = desired
  }

  public mutating func record(_ fact: Evidence) {
    evidence.insert(fact)
  }

  public var acknowledged: Bool { evidence.contains(.accepted) }

  /// Derive the current decision from the evidence set, independent of arrival order.
  public var resolution: Resolution {
    let reads = evidence.compactMap { fact -> (round: Int, value: ResourceState?, after: Bool)? in
      guard case .read(let round, let value, let after) = fact else { return nil }
      return (round, value, after)
    }
    guard let latest = reads.max(by: { $0.round < $1.round }),
      reads.count(where: { $0.round == latest.round }) == 1,
      let observed = latest.value
    else {
      return Resolution(.rescan, "Read the key again. Coverage is missing or ambiguous.")
    }

    // A post-submission read may arrive before the intent's send record.
    let sent =
      reads.contains(where: { $0.after }) || acknowledged
      || evidence.contains(.timeout) || evidence.contains(.submitted)
    if sent && !latest.after {
      if acknowledged || evidence.contains(.timeout) {
        return Resolution(.rescan, "Read back the key before deciding whether to retry.")
      }
      return Resolution(.hold, "Delivery is pending. The earlier observation cannot confirm it.")
    }

    if base == nil, observed != .absent {
      return Resolution(
        .adopt, "An unfamiliar artifact exists. Review ownership or choose another key.")
    }
    if observed == desired {
      return Resolution(
        .converged, "The observed value matches the plan. This does not identify the writer.")
    }
    if let base, observed != base {
      if desired == base {
        return Resolution(
          .externalEdit, "Only the destination changed. Preserve the external edit.")
      }
      return Resolution(
        .conflict, "Both sides changed. Preserve the observed value and review the difference.")
    }
    if sent {
      return Resolution(
        .hold, "The base is still visible. Resolve the earlier attempt before any retry.")
    }
    if desired == .absent {
      return Resolution(
        .remove, "Only the local side removed this key. Review the proposed deletion.")
    }
    return Resolution(
      .publish, "The destination matches the expected base. Review the proposed write.")
  }
}
