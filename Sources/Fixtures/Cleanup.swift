import Foundation
import GRDB
import Publication

public struct Cleanup: Codable, Sendable {
  public let approval: String
  public let summary: RetentionPlan
}

extension Workspace {
  public func cleanupPlan() throws -> Cleanup {
    try queue.read { db in try prepareCleanup(db) }
  }

  /// Delete only reviewed history. Baselines and immutable exports have independent lifetimes.
  public func cleanup(approval: String) throws -> Cleanup {
    try queue.write { db in
      let proposal = try prepareCleanup(db)
      guard approval == proposal.approval else { throw PublicationError.staleApproval }
      for id in proposal.summary.metadataOnly {
        try db.execute(
          sql: """
            UPDATE receipt SET masked = '', masks = NULL, maskRules = NULL, expired = 1 WHERE id = ? AND expired = 0
            """, arguments: [id])
      }
      for id in proposal.summary.remove {
        try db.execute(sql: "DELETE FROM receipt WHERE id = ?", arguments: [id])
      }
      return proposal
    }
  }

  private func prepareCleanup(_ db: Database) throws -> Cleanup {
    // Logical budget for the preview. SQLite page, index and journal overhead are excluded.
    let entries = try Row.fetchAll(
      db,
      sql: """
        SELECT id, remote, item, recorded,
               COALESCE(length(masks), 0) + COALESCE(length(maskRules), 0) + length(CAST(masked AS BLOB)) AS payload,
               length(remote || item || revision || rule || outcome || COALESCE(filename, '')) + 64 AS metadata
        FROM receipt
        """
    ).map { row -> RetentionEntry in
      let remote: String = row["remote"]
      let item: String = row["item"]
      return RetentionEntry(
        id: row["id"], key: remote + "/" + item,
        recordedAt: Date(timeIntervalSince1970: row["recorded"]),
        metadataBytes: row["metadata"], payloadBytes: row["payload"])
    }
    let summary = Retention.plan(entries, now: clock(), byteLimit: 8 * 1024 * 1024)
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let approval = digest(try encoder.encode([output.path, digest(try encoder.encode(summary))]))
    return Cleanup(approval: approval, summary: summary)
  }
}
