import Foundation
import GRDB
import Publication

public enum Remote: String, CaseIterable, Codable, Sendable {
  case discard, folder
}

public struct Receipt: Codable, Sendable, Identifiable {
  public let id: Int
  public let remote: Remote
  public let outcome: Outcome
  public let revision: String
  public let masked: String
  public let replacements: Int
  public let rule: String
}

/// Local fixtures only. No arbitrary source paths, credentials or live adapters.
public final class Workspace: Sendable {
  private let queue: DatabaseQueue
  public let output: URL

  public static func development(id: UUID? = nil) throws -> Workspace {
    if let id {
      return try Workspace(
        root: FileManager.default.temporaryDirectory
          .appending(path: "Drawbridge-" + id.uuidString))
    }
    let base = try FileManager.default.url(
      for: .applicationSupportDirectory,
      in: .userDomainMask, appropriateFor: nil, create: true)
    return try Workspace(
      root: base.appending(path: "Drawbridge Fixtures")
        .appending(path: "default"))
  }

  public init(root: URL) throws {
    output = root.appending(path: "Exports")
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    var config = Configuration()
    config.busyMode = .timeout(3)
    queue = try DatabaseQueue(
      path: root.appending(path: "fixtures.sqlite").path, configuration: config)
    var migrations = DatabaseMigrator()
    migrations.registerMigration("receipts-v1") { db in
      try db.execute(
        sql: """
          CREATE TABLE receipt (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              remote TEXT NOT NULL, outcome TEXT NOT NULL,
              revision TEXT NOT NULL, masked TEXT NOT NULL,
              replacements INTEGER NOT NULL, rule TEXT NOT NULL
          )
          """)
    }
    try migrations.migrate(queue)
  }

  private func destination(_ remote: Remote) throws -> any Destination {
    switch remote {
    case .discard: Discard()
    case .folder: try Folder(url: output)
    }
  }

  private func prepare(_ example: Example, _ destination: any Destination, _ db: Database) throws
    -> (Review, Artifact)
  {
    let (artifact, count) = try Profile.project(example)
    let last = try Row.fetchOne(
      db,
      sql: "SELECT id, revision FROM receipt WHERE remote = ? ORDER BY id DESC LIMIT 1",
      arguments: [destination.identifier])
    let plan = try Plan(
      scope: output.path, remote: destination.identifier,
      inputRevision: digest(Data(example.text.utf8)), policy: Profile.version,
      artifact: artifact, previous: last?["revision"], generation: last?["id"] ?? 0,
      observation: destination.observe(artifact))
    return (
      Review(
        example: example, masked: String(decoding: artifact.bytes, as: UTF8.self),
        rule: Profile.version, replacements: count, plan: plan), artifact
    )
  }

  public func plan(_ example: Example, to remote: Remote) throws -> Review {
    try queue.read { db in try prepare(example, destination(remote), db).0 }
  }

  public func push(_ example: Example, to remote: Remote, approval: String) throws -> Receipt {
    // A short local transaction serializes fixture writers. A file surviving a failed
    // commit is recognized by content on the next plan. Never do network I/O here.
    try queue.write { db in
      let target = try destination(remote)
      let (review, artifact) = try prepare(example, target, db)
      try review.plan.validate(approval: approval)
      let result = try target.deliver(artifact)
      try db.execute(
        sql: """
          INSERT INTO receipt (remote, outcome, revision, masked, replacements, rule)
          VALUES (?, ?, ?, ?, ?, ?)
          """,
        arguments: [
          remote.rawValue, result.rawValue, artifact.revision,
          review.masked, review.replacements, review.rule,
        ])
      return Receipt(
        id: Int(db.lastInsertedRowID), remote: remote, outcome: result,
        revision: artifact.revision, masked: review.masked, replacements: review.replacements,
        rule: review.rule)
    }
  }

  public func history() throws -> [Receipt] {
    try queue.read { db in
      try Row.fetchAll(db, sql: "SELECT * FROM receipt ORDER BY id DESC LIMIT 100").map { row in
        guard let remote = Remote(rawValue: row["remote"]),
          let outcome = Outcome(rawValue: row["outcome"])
        else {
          throw PublicationError.invalidWorkspace
        }
        return Receipt(
          id: row["id"], remote: remote, outcome: outcome,
          revision: row["revision"], masked: row["masked"],
          replacements: row["replacements"], rule: row["rule"])
      }
    }
  }
}
