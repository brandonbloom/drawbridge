import Darwin
import Foundation

/// Immutable, content-addressed files in an app-owned directory.
public final class Folder: Destination {
  public let identifier = "folder"
  private let directory: Int32

  public init(url: URL) throws {
    directory = open(url.path, O_DIRECTORY | O_RDONLY | O_NOFOLLOW | O_CLOEXEC)
    guard directory >= 0 else { throw PublicationError.invalidWorkspace }
  }

  deinit { close(directory) }

  public static func name(for revision: String) -> String { revision + ".txt" }

  public func observe(_ artifact: Artifact) throws -> Observation {
    let fd = openat(
      directory, Self.name(for: artifact.revision),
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
    let temporary = ".pending-" + UUID().uuidString
    let fd = openat(directory, temporary, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
    guard fd >= 0 else { throw PublicationError.invalidWorkspace }
    defer { unlinkat(directory, temporary, 0) }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    try handle.write(contentsOf: artifact.bytes)
    try handle.synchronize()
    try handle.close()
    let target = Self.name(for: artifact.revision)
    if renameatx_np(directory, temporary, directory, target, UInt32(RENAME_EXCL)) == 0 {
      return .created
    }
    guard errno == EEXIST else { throw PublicationError.invalidWorkspace }
    guard try observe(artifact) == .matching else { throw PublicationError.conflict }
    return .reconciled
  }
}
