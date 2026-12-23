import Fixtures
import Foundation
import Publication
import Testing

private func temporary<T>(_ body: (URL) throws -> T) throws -> T {
  let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
  defer { try? FileManager.default.removeItem(at: root) }
  return try body(root)
}

@Test(arguments: [Example.flight, .delayed, .dinner])
func deterministic(_ example: Example) throws {
  try temporary { root in
    let workspace = try Workspace(root: root)
    let first = try workspace.plan(example, to: .discard)
    let second = try workspace.plan(example, to: .discard)
    #expect(first.plan.approval == second.plan.approval)
    #expect(first.replacements == (example == .dinner ? 0 : 1))
    #expect(!first.masked.contains("X7K2PQ"))
    #expect(first.masked == example.text.replacingOccurrences(of: "X7K2PQ", with: "•••"))
    #expect(try workspace.history().isEmpty)
  }
}

@Test func staleApprovals() throws {
  try temporary { root in
    let workspace = try Workspace(root: root)
    let approval = try workspace.plan(.flight, to: .discard).plan.approval
    #expect(throws: PublicationError.staleApproval) {
      try workspace.push(.delayed, to: .discard, approval: approval)
    }
    #expect(throws: PublicationError.staleApproval) {
      try workspace.push(.flight, to: .folder, approval: approval)
    }
    let result = try workspace.push(.flight, to: .discard, approval: approval)
    #expect(result.outcome == .simulated)
    #expect(try workspace.plan(.flight, to: .discard).plan.change == .unchanged)
    #expect(try workspace.plan(.flight, to: .folder).plan.change == .add)
    #expect(try workspace.plan(.delayed, to: .discard).plan.change == .update)
    #expect(throws: PublicationError.staleApproval) {
      try workspace.push(.flight, to: .discard, approval: approval)
    }
    #expect(try FileManager.default.contentsOfDirectory(atPath: workspace.output.path).isEmpty)
  }
}

@Test func restartAndContent() throws {
  try temporary { root in
    let first = try Workspace(root: root)
    let review = try first.plan(.flight, to: .folder)
    let result = try first.push(.flight, to: .folder, approval: review.plan.approval)
    let path = first.output.appending(path: Folder.name(for: result.revision))
    #expect(try Data(contentsOf: path) == Data(review.masked.utf8))
    let second = try Workspace(root: root)
    #expect(try second.history().first?.masked == review.masked)
    #expect(try second.plan(.flight, to: .folder).plan.change == .unchanged)
    try Data("external edit".utf8).write(to: path)
    let conflict = try second.plan(.flight, to: .folder)
    #expect(conflict.plan.change == .conflict)
    #expect(throws: PublicationError.conflict) {
      try second.push(.flight, to: .folder, approval: conflict.plan.approval)
    }
    #expect(try String(contentsOf: path, encoding: .utf8) == "external edit")
  }
}

@Test func lostReceipt() throws {
  try temporary { root in
    let store = try Workspace(root: root)
    let first = try store.plan(.flight, to: .folder)
    let (artifact, _) = try Profile.project(.flight)
    let folder = try Folder(url: store.output)
    #expect(try folder.deliver(artifact) == .created)
    #expect(throws: PublicationError.staleApproval) {
      try store.push(.flight, to: .folder, approval: first.plan.approval)
    }
    let next = try store.plan(.flight, to: .folder)
    #expect(
      try store.push(.flight, to: .folder, approval: next.plan.approval).outcome == .reconciled)
  }
}

@Test func symlinkConflict() throws {
  try temporary { root in
    let workspace = try Workspace(root: root)
    let target = root.appending(path: "unrelated")
    let (artifact, _) = try Profile.project(.flight)
    try artifact.bytes.write(to: target)
    let name = Folder.name(for: artifact.revision)
    try FileManager.default.createSymbolicLink(
      at: workspace.output.appending(path: name),
      withDestinationURL: target)
    #expect(try workspace.plan(.flight, to: .folder).plan.change == .conflict)
    #expect(throws: PublicationError.conflict) {
      try Folder(url: workspace.output).deliver(artifact)
    }
    #expect(try Data(contentsOf: target) == artifact.bytes)
  }
}

@Test func concurrentWriters() async throws {
  let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: root) }
  let first = try Workspace(root: root)
  let second = try Workspace(root: root)
  let token = try first.plan(.flight, to: .discard).plan.approval
  let wins = try await withThrowingTaskGroup(of: Int.self) { group in
    for store in [first, second] {
      group.addTask {
        do {
          _ = try store.push(.flight, to: .discard, approval: token)
          return 1
        } catch PublicationError.staleApproval {
          return 0
        }
      }
    }
    var count = 0
    for try await result in group { count += result }
    return count
  }
  #expect(wins == 1)
  #expect(try first.history().count == 1)
}

@Test func independentKeysAndHistoricalMasks() throws {
  try temporary { root in
    let store = try Workspace(root: root)
    let meal = try store.plan(.dinner, to: .discard)
    let flight = try store.plan(.flight, to: .discard)
    let receipt = try store.push(.flight, to: .discard, approval: flight.plan.approval)
    #expect(receipt.key == "journey")
    #expect(receipt.masks.count == 1)
    _ = try store.push(.dinner, to: .discard, approval: meal.plan.approval)
    #expect(try store.plan(.flight, to: .discard).plan.change == .unchanged)
    #expect(try store.plan(.delayed, to: .discard).plan.change == .update)
    let reopened = try Workspace(root: root)
    #expect(try reopened.history().last?.masks == flight.masks)
  }
}

@Test func copyPolicyBindsApprovedFilename() throws {
  try temporary { root in
    let store = try Workspace(root: root)
    let original = try store.plan(.flight, to: .folderCopy)
    let path = store.output.appending(path: try #require(original.outputName))
    try Data("external".utf8).write(to: path)
    #expect(throws: PublicationError.staleApproval) {
      try store.push(.flight, to: .folderCopy, approval: original.plan.approval)
    }
    #expect(try store.plan(.flight, to: .folder).plan.change == .conflict)
    let copy = try store.plan(.flight, to: .folderCopy)
    #expect(copy.outputName != original.outputName)
    let receipt = try store.push(.flight, to: .folderCopy, approval: copy.plan.approval)
    let sibling = store.output.appending(path: try #require(receipt.outputName))
    #expect(try Data(contentsOf: sibling) == Data(copy.masked.utf8))
    #expect(try Data(contentsOf: path) == Data("external".utf8))
    try Data("another edit".utf8).write(to: sibling)
    #expect(try store.plan(.flight, to: .folderCopy).plan.change == .conflict)
  }
}

@Test(arguments: [Example.agenda, .availability])
func calendarEndToEnd(_ example: Example) throws {
  try temporary { root in
    let store = try Workspace(root: root)
    let preview = try store.plan(example, to: .folder)
    let name = try #require(preview.outputName)
    #expect(name.hasSuffix(".ics"))
    let receipt = try store.push(example, to: .folder, approval: preview.plan.approval)
    let output = try Data(contentsOf: store.output.appending(path: name))
    #expect(output == Data(preview.masked.utf8))
    #expect(receipt.masked == preview.masked)
    #expect(receipt.masks == preview.masks)
    #expect(receipt.replacements == (example == .agenda ? 2 : 0))
    let rules = example == .agenda ? [["travel.confirmation@1"], ["meeting.passcode@1"]] : []
    #expect(preview.maskRules == rules)
    #expect(receipt.maskRules == rules)
    #expect(try Workspace(root: root).history().first?.maskRules == rules)
    for span in receipt.masks {
      #expect(output[span] == Data("•••".utf8))
    }
    #expect(!preview.masked.contains("632951"))
    #expect(try store.plan(example, to: .folder).plan.change == .unchanged)
    #expect(try store.plan(example, to: .discard).plan.change == .add)
    #expect(!preview.masked.contains("X7K2PQ"))
    #expect(!preview.masked.contains("4829"))
  }
}

@Test func historyCleanupRevalidatesAndKeepsBaselines() throws {
  try temporary { root in
    let origin = Date(timeIntervalSince1970: 1_800_000_000)
    func session(day: Int) throws -> Workspace {
      try Workspace(root: root, clock: { origin.addingTimeInterval(Double(day) * 86400) })
    }
    let initial = try session(day: 0)
    let plan = try initial.plan(.agenda, to: .folder)
    let receipt = try initial.push(.agenda, to: .folder, approval: plan.plan.approval)
    let early = try initial.cleanupPlan()
    #expect(early.summary.keep == [receipt.id])
    let month = try session(day: 30)
    #expect(throws: PublicationError.staleApproval) {
      try month.cleanup(approval: early.approval)
    }
    let preview = try month.cleanupPlan()
    #expect(preview.summary.metadataOnly == [receipt.id])
    #expect(try month.history().first?.masked == plan.masked)
    _ = try month.cleanup(approval: preview.approval)
    let trimmed = try #require(try month.history().first)
    #expect(trimmed.payloadExpired)
    #expect(trimmed.masked.isEmpty && trimmed.masks.isEmpty && trimmed.maskRules.isEmpty)
    #expect(trimmed.rule == receipt.rule)
    let late = try session(day: 120)
    let expired = try late.cleanupPlan()
    #expect(expired.summary.remove == [receipt.id])
    _ = try late.cleanup(approval: expired.approval)
    #expect(try late.history().isEmpty)
    #expect(try late.plan(.agenda, to: .folder).plan.change == .unchanged)
    let filename = try #require(plan.outputName)
    #expect(try Data(contentsOf: late.output.appending(path: filename)) == Data(plan.masked.utf8))
  }
}
