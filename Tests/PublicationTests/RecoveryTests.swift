import Foundation
import Testing

@testable import Fixtures
@testable import Publication

final class RecoveryTests: Sendable {
  private let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

  deinit { try? FileManager.default.removeItem(at: root) }

  @Test func failedTransactionAfterDelivery() throws {
    // Abort after both the file rename and receipt insert. The transaction
    // must roll back the receipt and leave a recoverable immutable export.
    let original: Review
    do {
      let store = try Workspace(root: root)
      original = try store.plan(.flight, to: .folder)
      try store.queue.write { db in
        try db.execute(
          sql: """
            CREATE TEMP TRIGGER fail_baseline BEFORE INSERT ON baseline BEGIN
              SELECT RAISE(ABORT, 'simulated baseline failure');
            END
            """)
      }
      #expect(throws: (any Error).self) {
        try store.push(.flight, to: .folder, approval: original.plan.approval)
      }
      #expect(try store.history().isEmpty)
    }

    let restarted = try Workspace(root: root)
    let recovery = try restarted.plan(.flight, to: .folder)
    #expect(recovery.plan.observation == .matching)
    #expect(recovery.plan.generation == 0)
    #expect(throws: PublicationError.staleApproval) {
      try restarted.push(.flight, to: .folder, approval: original.plan.approval)
    }
    let receipt = try restarted.push(.flight, to: .folder, approval: recovery.plan.approval)
    #expect(receipt.outcome == .reconciled)
    #expect(try restarted.history().map(\.id) == [receipt.id])
    #expect(try restarted.plan(.flight, to: .folder).plan.change == .unchanged)
  }

  @Test(arguments: [true, false])
  func changedDuringRecovery(deleted: Bool) throws {
    let store = try Workspace(root: root)
    let (artifact, _) = try Profile.project(.flight)
    let folder = try Folder(url: store.output)
    _ = try folder.deliver(artifact)
    let recovery = try store.plan(.flight, to: .folder)
    let file = store.output.appending(path: folder.filename(for: artifact))
    let edit = Data("collaborator".utf8)
    if deleted {
      try FileManager.default.removeItem(at: file)
    } else {
      try edit.write(to: file)
    }
    let restarted = try Workspace(root: root)
    #expect(throws: PublicationError.staleApproval) {
      try restarted.push(.flight, to: .folder, approval: recovery.plan.approval)
    }
    #expect(try restarted.history().isEmpty)
    if deleted {
      #expect(!FileManager.default.fileExists(atPath: file.path))
    } else {
      #expect(try Data(contentsOf: file) == edit)
    }
  }

  @Test func partialWriteOutOfSpace() throws {
    let store = try Workspace(root: root)
    let folder = try Folder(url: store.output)
    let (artifact, _) = try Profile.project(.flight)
    #expect(throws: POSIXError(.ENOSPC)) {
      try folder.deliver(artifact) { file, bytes in
        try file.write(contentsOf: bytes.prefix(5))
        throw POSIXError(.ENOSPC)
      }
    }
    #expect(try FileManager.default.contentsOfDirectory(atPath: store.output.path).isEmpty)
    #expect(try folder.deliver(artifact) == .created)
    #expect(try folder.observe(artifact) == .matching)
  }

  @Test func competingEditDuringStaging() throws {
    let store = try Workspace(root: root)
    let folder = try Folder(url: store.output)
    let (artifact, _) = try Profile.project(.flight)
    let name = folder.filename(for: artifact)
    let destination = store.output.appending(path: name)
    let edit = Data("external change".utf8)
    #expect(throws: PublicationError.conflict) {
      try folder.deliver(artifact) { file, bytes in
        try file.write(contentsOf: bytes)
        try edit.write(to: destination, options: .withoutOverwriting)
      }
    }
    #expect(try Data(contentsOf: destination) == edit)
    #expect(try FileManager.default.contentsOfDirectory(atPath: store.output.path) == [name])
  }

  @Test func simultaneousFolderApprovals() async throws {
    let first = try Workspace(root: root)
    let second = try Workspace(root: root)
    let review = try first.plan(.flight, to: .folder)
    let winners = try await withThrowingTaskGroup(of: Int.self) { group in
      for store in [first, second] {
        group.addTask {
          do {
            let receipt = try store.push(.flight, to: .folder, approval: review.plan.approval)
            #expect(receipt.outcome == .created)
            return 1
          } catch PublicationError.staleApproval {
            return 0
          }
        }
      }
      return try await group.reduce(0, +)
    }
    #expect(winners == 1)
    #expect(try second.history().count == 1)
    let files = try FileManager.default.contentsOfDirectory(atPath: first.output.path)
    #expect(files == [try #require(review.outputName)])
  }
}
