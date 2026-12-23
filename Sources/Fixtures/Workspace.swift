import Foundation
import GRDB
import Publication

public enum Remote: String, CaseIterable, Codable, Sendable {
  case discard, folder
  case folderCopy = "folder-copy"
}

public struct Receipt: Codable, Sendable, Identifiable {
  public let id: Int
  public let recordedAt: Date
  public let payloadExpired: Bool
  public let key: String
  public let masks: [Range<Int>]
  public let maskRules: [[String]]
  public let outputName: String?
  public let remote: Remote
  public let outcome: Outcome
  public let revision: String
  public let masked: String
  public let replacements: Int
  public let rule: String
}

/// Local fixtures only. No arbitrary source paths, credentials or live adapters.
public final class Workspace: Sendable {
  let queue: DatabaseQueue
  let clock: @Sendable () -> Date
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

  public init(root: URL, clock: @escaping @Sendable () -> Date = { Date() }) throws {
    self.clock = clock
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
    migrations.registerMigration("keyed-reviews-v2") { db in
      try db.execute(
        sql: """
          ALTER TABLE receipt ADD COLUMN item TEXT NOT NULL DEFAULT 'journey';
          ALTER TABLE receipt ADD COLUMN masks BLOB;
          ALTER TABLE receipt ADD COLUMN filename TEXT;
          CREATE TABLE baseline (
              remote TEXT NOT NULL, item TEXT NOT NULL,
              generation INTEGER NOT NULL, revision TEXT NOT NULL,
              PRIMARY KEY (remote, item)
          );
          """)
      // Only the dinner fixture had an independent identity in the first build.
      try db.execute(
        sql: "UPDATE receipt SET item = 'meal' WHERE revision = ?",
        arguments: [digest(Data(Example.dinner.text.utf8))])
      try db.execute(
        sql: """
          INSERT INTO baseline
          SELECT remote, item, id, revision FROM receipt
          WHERE id IN (SELECT MAX(id) FROM receipt GROUP BY remote, item)
          """)
    }
    migrations.registerMigration("history-v3") { db in
      // Older fixture receipts have no timestamp. Start their retention window on migration.
      try db.execute(
        sql: """
          ALTER TABLE receipt ADD COLUMN recorded REAL NOT NULL DEFAULT 0;
          ALTER TABLE receipt ADD COLUMN expired INTEGER NOT NULL DEFAULT 0;
          """)
      try db.execute(
        sql: "UPDATE receipt SET recorded = ?", arguments: [clock().timeIntervalSince1970])
    }
    migrations.registerMigration("mask-rules-v4") { db in
      try db.execute(sql: "ALTER TABLE receipt ADD COLUMN maskRules BLOB")
    }
    try migrations.migrate(queue)
  }

  private func prepare(_ example: Example, _ remote: Remote, _ db: Database) throws
    -> (Review, Artifact, any Destination)
  {
    let scrubbed = try Profile.inspect(example)
    let artifact = scrubbed.artifact
    let target: any Destination
    let outputName: String?
    switch remote {
    case .discard:
      target = Discard()
      outputName = nil
    case .folder, .folderCopy:
      let folder = try Folder(
        url: output, policy: remote == .folder ? .hold : .preserveBoth,
        artifact: artifact)
      outputName = folder.filename(for: artifact)
      target = folder
    }
    let last = try Row.fetchOne(
      db,
      sql: """
        SELECT generation, revision FROM baseline WHERE remote = ? AND item = ?
        """, arguments: [target.identifier, example.key])
    let plan = try Plan(
      scope: output.appending(path: outputName ?? "simulation").path,
      key: example.key, remote: target.identifier,
      inputRevision: digest(Data(example.text.utf8)), policy: example.policy,
      artifact: artifact, previous: last?["revision"], generation: last?["generation"] ?? 0,
      observation: target.observe(artifact))
    let review = Review(
      example: example, masked: String(decoding: artifact.bytes, as: UTF8.self),
      rule: example.policy,
      replacements: scrubbed.masks.count, plan: plan,
      masks: scrubbed.masks, maskRules: scrubbed.maskRules, outputName: outputName)
    return (review, artifact, target)
  }

  public func plan(_ example: Example, to remote: Remote) throws -> Review {
    try queue.read { db in try prepare(example, remote, db).0 }
  }

  public func push(_ example: Example, to remote: Remote, approval: String) throws -> Receipt {
    // A short local transaction serializes fixture writers. A file surviving a failed
    // commit is recognized by content on the next plan. Never do network I/O here.
    try queue.write { db in
      let (review, artifact, target) = try prepare(example, remote, db)
      try review.plan.validate(approval: approval)
      let result: Outcome
      if review.plan.observation == .matching {
        // Recover a lost receipt without staging another copy or recreating a
        // file removed since the recovery plan was approved.
        guard try target.observe(artifact) == .matching else {
          throw PublicationError.staleApproval
        }
        result = .reconciled
      } else {
        result = try target.deliver(artifact)
      }
      let now = clock()
      try db.execute(
        sql: """
          INSERT INTO receipt (remote, outcome, revision, masked, replacements, rule, item, masks, filename, recorded, maskRules)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          """,
        arguments: [
          remote.rawValue, result.rawValue, artifact.revision,
          review.masked, review.replacements, review.rule, example.key,
          try JSONEncoder().encode(review.masks), review.outputName, now.timeIntervalSince1970,
          try JSONEncoder().encode(review.maskRules),
        ])
      let id = Int(db.lastInsertedRowID)
      try db.execute(
        sql: """
          INSERT INTO baseline (remote, item, generation, revision) VALUES (?, ?, ?, ?)
          ON CONFLICT(remote, item) DO UPDATE SET generation = excluded.generation, revision = excluded.revision
          """, arguments: [remote.rawValue, example.key, id, artifact.revision])
      return Receipt(
        id: id, recordedAt: now, payloadExpired: false, key: example.key, masks: review.masks,
        maskRules: review.maskRules, outputName: review.outputName,
        remote: remote, outcome: result,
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
        let data: Data? = row["masks"]
        let masks = try data.map { try JSONDecoder().decode([Range<Int>].self, from: $0) } ?? []
        let rules: Data? = row["maskRules"]
        let maskRules = try rules.map { try JSONDecoder().decode([[String]].self, from: $0) } ?? []
        return Receipt(
          id: row["id"], recordedAt: Date(timeIntervalSince1970: row["recorded"]),
          payloadExpired: row["expired"], key: row["item"], masks: masks,
          maskRules: maskRules, outputName: row["filename"],
          remote: remote, outcome: outcome,
          revision: row["revision"], masked: row["masked"],
          replacements: row["replacements"], rule: row["rule"])
      }
    }
  }
}
