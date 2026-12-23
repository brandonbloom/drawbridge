import CryptoKit
import Foundation

public func digest(_ bytes: Data) -> String {
  SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
}

public enum Change: String, Codable, Sendable {
  case add, update, unchanged, conflict
}

public enum Observation: String, Codable, Sendable {
  case absent, matching, unexpected, simulated
}

public enum Outcome: String, Codable, Sendable {
  case simulated, created, reconciled
}

public enum PublicationError: Error, Equatable, Sendable {
  case staleApproval, conflict, unchanged, invalidContent, invalidWorkspace
}

/// Only the validated output crosses the destination boundary.
public struct Artifact: Sendable {
  public enum FileType: String, Sendable { case txt, ics }
  public let fileType: FileType
  public let bytes: Data
  public var revision: String { digest(bytes) }

  public init(bytes: Data, fileType: FileType = .txt) {
    self.fileType = fileType
    self.bytes = bytes
  }
}

public protocol Destination {
  var identifier: String { get }
  func observe(_ artifact: Artifact) throws -> Observation
  func deliver(_ artifact: Artifact) throws -> Outcome
}

public struct Discard: Destination {
  public let identifier = "discard"
  public init() {}
  public func observe(_ artifact: Artifact) -> Observation { .simulated }
  public func deliver(_ artifact: Artifact) -> Outcome { .simulated }
}

public struct Plan: Sendable, Codable {
  public let key: String
  public let remote: String
  public let revision: String
  public let generation: Int
  public let observation: Observation
  public let change: Change
  public let approval: String

  public var actionable: Bool { change == .add || change == .update }

  public init(
    scope: String, key: String, remote: String, inputRevision: String, policy: String,
    artifact: Artifact, previous: String?, generation: Int, observation: Observation
  ) throws {
    self.key = key
    self.remote = remote
    self.generation = generation
    self.observation = observation
    revision = artifact.revision
    if observation == .unexpected {
      change = .conflict
    } else if previous == revision && (observation == .matching || observation == .simulated) {
      change = .unchanged
    } else {
      change = previous == nil ? .add : .update
    }
    let fields = [
      scope, key, remote, artifact.fileType.rawValue, inputRevision, policy, revision,
      previous ?? "",
      String(generation), observation.rawValue, change.rawValue,
    ]
    approval = digest(try JSONEncoder().encode(fields))
  }

  public func validate(approval supplied: String) throws {
    guard supplied == approval else { throw PublicationError.staleApproval }
    guard change != .conflict else { throw PublicationError.conflict }
    guard actionable else { throw PublicationError.unchanged }
  }
}
