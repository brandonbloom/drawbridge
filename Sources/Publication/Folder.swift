import Darwin
import Foundation

/// Immutable, content-addressed files in an app-owned directory.
public final class Folder: Destination {
  public enum ConflictPolicy: Sendable { case hold, preserveBoth }
  public var identifier: String { policy == .hold ? "folder" : "folder-copy" }
  private let policy: ConflictPolicy
  private let sibling: Bool
  private let directory: Int32

  public init(url: URL, policy: ConflictPolicy = .hold, artifact: Artifact? = nil) throws {
    self.policy = policy
    directory = open(url.path, O_DIRECTORY | O_RDONLY | O_NOFOLLOW | O_CLOEXEC)
    guard directory >= 0 else { throw PublicationError.invalidWorkspace }
    do {
      if policy == .preserveBoth, let artifact {
        sibling =
          try Self.observe(
            directory, Self.name(for: artifact.revision, type: artifact.fileType), artifact)
          == .unexpected
      } else {
        sibling = false
      }
    } catch {
      close(directory)
      throw error
    }
  }

  deinit { close(directory) }

  public static func name(for revision: String, type: Artifact.FileType = .txt) -> String {
    revision + "." + type.rawValue
  }

  public func filename(for artifact: Artifact) -> String {
    Self.name(for: artifact.revision + (sibling ? "-copy" : ""), type: artifact.fileType)
  }

  public func observe(_ artifact: Artifact) throws -> Observation {
    try Self.observe(directory, filename(for: artifact), artifact)
  }

  private static func observe(_ directory: Int32, _ name: String, _ artifact: Artifact) throws
    -> Observation
  {
    let fd = openat(
      directory, name,
      O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
    guard fd >= 0 else {
      if errno == ENOENT { return .absent }
      if errno == ELOOP { return .unexpected }
      throw PublicationError.invalidWorkspace
    }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    defer { try? handle.close() }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
      info.st_nlink == 1, info.st_size == artifact.bytes.count
    else { return .unexpected }
    let bytes = try handle.read(upToCount: artifact.bytes.count + 1) ?? Data()
    return bytes == artifact.bytes ? .matching : .unexpected
  }

  public func deliver(_ artifact: Artifact) throws -> Outcome {
    try deliver(artifact) { handle, bytes in
      try handle.write(contentsOf: bytes)
      try handle.synchronize()
    }
  }

  func deliver(_ artifact: Artifact, stage: (FileHandle, Data) throws -> Void) throws -> Outcome {
    let temporary = ".pending-" + UUID().uuidString
    let fd = openat(directory, temporary, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
    guard fd >= 0 else { throw PublicationError.invalidWorkspace }
    defer { unlinkat(directory, temporary, 0) }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    try stage(handle, artifact.bytes)
    try handle.close()
    let target = filename(for: artifact)
    let created = renameatx_np(directory, temporary, directory, target, UInt32(RENAME_EXCL)) == 0
    guard created || errno == EEXIST else { throw PublicationError.invalidWorkspace }
    // A rename alone does not establish what is readable at the destination.
    guard try observe(artifact) == .matching else { throw PublicationError.conflict }
    return created ? .created : .reconciled
  }
}
