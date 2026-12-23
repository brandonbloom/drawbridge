import Publication
import Testing

struct ReconciliationTests {
  private let a: ResourceState = .value("A")
  private let b: ResourceState = .value("B")
  private let c: ResourceState = .value("C")

  @Test func threeWayDecision() {
    func decision(_ base: ResourceState?, _ desired: ResourceState, _ observed: ResourceState?)
      -> ReconciliationDecision
    {
      var state = Reconciliation(base: base, desired: desired)
      state.record(.read(round: 1, result: observed, afterSubmission: false))
      return state.resolution.decision
    }
    #expect(decision(a, b, a) == .publish)
    #expect(decision(a, a, b) == .externalEdit)
    #expect(decision(a, a, .absent) == .externalEdit)
    #expect(decision(a, b, b) == .converged)
    #expect(decision(a, b, c) == .conflict)
    #expect(decision(a, b, .absent) == .conflict)
    #expect(decision(a, .absent, b) == .conflict)
    #expect(decision(a, .absent, a) == .remove)
    #expect(decision(a, .absent, .absent) == .converged)
    #expect(decision(a, .absent, nil) == .rescan)
    #expect(decision(nil, b, a) == .adopt)
    #expect(decision(nil, b, b) == .adopt)
    #expect(decision(nil, b, .absent) == .publish)
  }

  @Test func delayedReceiptNeverErasesAnEdit() {
    let facts: [Reconciliation.Evidence] = [
      .read(round: 1, result: a, afterSubmission: false), .submitted, .timeout,
      .read(round: 2, result: c, afterSubmission: true), .accepted,
    ]
    var count = 0
    func check(_ state: Reconciliation, remaining: [Reconciliation.Evidence]) {
      guard !remaining.isEmpty else {
        #expect(state.acknowledged)
        #expect(state.resolution.decision == .conflict)
        count += 1
        return
      }
      for index in remaining.indices {
        var next = state
        var rest = remaining
        let fact = rest.remove(at: index)
        next.record(fact)
        let before = next.resolution
        next.record(fact)
        #expect(next.resolution == before)
        check(next, remaining: rest)
      }
    }
    check(Reconciliation(base: a, desired: b), remaining: facts)
    #expect(count == 120)
  }

  @Test func unknownCoverageAndRetrySafety() {
    var state = Reconciliation(base: a, desired: b)
    #expect(state.resolution.decision == .rescan)
    state.record(.read(round: 1, result: a, afterSubmission: false))
    state.record(.timeout)
    #expect(state.resolution.decision == .rescan)
    state.record(.read(round: 2, result: a, afterSubmission: true))
    #expect(state.resolution.decision == .hold)
    state.record(.read(round: 2, result: b, afterSubmission: true))
    #expect(state.resolution.decision == .rescan)
    state.record(.read(round: 3, result: b, afterSubmission: true))
    #expect(state.resolution.decision == .converged)
    #expect(!state.acknowledged)
  }

  @Test func readbackBeforeSendRecordCannotAuthorizeRetry() {
    var state = Reconciliation(base: a, desired: b)
    state.record(.read(round: 2, result: a, afterSubmission: true))
    #expect(state.resolution.decision == .hold)
    state.record(.submitted)
    #expect(state.resolution.decision == .hold)
  }

  @Test func scriptedOutcomes() {
    let partial = ReplayScenario.partial.final
    #expect(partial.map(\.key) == ["agenda", "feed"])
    #expect(partial.map(\.decision) == [.conflict, .converged])
    #expect(partial.map(\.acknowledged) == [false, true])
    #expect(ReplayScenario.lostReceipt.final.first?.decision == .converged)
    #expect(ReplayScenario.lostReceipt.final.first?.acknowledged == false)
    #expect(ReplayScenario.lateAck.final.first?.decision == .conflict)
    #expect(ReplayScenario.lateAck.final.first?.acknowledged == true)
    #expect(ReplayScenario.staleCursor.final.first?.decision == .rescan)
    #expect(ReplayScenario.unmanaged.final.first?.decision == .adopt)
    #expect(ReplayScenario.deleteEdit.final.first?.decision == .conflict)
  }
}
