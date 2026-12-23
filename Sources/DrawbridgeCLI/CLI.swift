import ArgumentParser
import Fixtures
import Foundation
import Publication

extension Example: ExpressibleByArgument {}
extension Remote: ExpressibleByArgument {}

@main
struct Drawbridge: ParsableCommand {
  static let configuration = CommandConfiguration(
    abstract: "Review and publish built-in fictional text in an isolated development workspace.",
    version: "0.1.0",
    subcommands: [
      Samples.self, Preview.self, Push.self, History.self, Prune.self, Replay.self, Rules.self,
    ])
}

struct Options: ParsableArguments {
  @Option(help: "Isolate this fixture run by UUID.")
  var workspace: String?
  @Flag(help: "Emit machine-readable JSON.")
  var json = false

  func run<T: Encodable>(_ operation: (Workspace) throws -> T, render: (T, Workspace) -> String)
    throws
  {
    do {
      let id = workspace.flatMap(UUID.init(uuidString:))
      if workspace != nil && id == nil { throw ValidationError("Expected a workspace UUID.") }
      let store = try Workspace.development(id: id)
      let value = try operation(store)
      if json {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        print(String(decoding: try encoder.encode(value), as: UTF8.self))
      } else {
        print(render(value, store))
      }
    } catch let failure as PublicationError {
      let name = String(describing: failure)
      let message =
        json ? "{\"error\":\"\(name)\"}" : "\(name). Review a fresh plan before pushing."
      FileHandle.standardError.write(Data((message + "\n").utf8))
      throw ExitCode(3)
    } catch let error as ValidationError {
      throw error
    } catch {
      throw ValidationError("Could not access the fixture workspace.")
    }
  }
}

struct Selection: ParsableArguments {
  @Option(help: "Built-in sample to inspect.")
  var example: Example = .flight
  @Option(help: "Simulate a push or create an immutable local export.")
  var remote: Remote = .discard
}

struct Preview: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "plan", abstract: "Inspect the exact proposed output.")
  @OptionGroup var options: Options
  @OptionGroup var selection: Selection

  func run() throws {
    try options.run(
      { try $0.plan(selection.example, to: selection.remote) },
      render: { review, store in
        var lines = [
          "\(review.plan.remote) · \(review.plan.change.rawValue)",
          review.masked, "\(review.replacements) masked · \(review.rule)",
        ]
        lines += maskSummary(review.maskRules)
        if let filename = review.outputName {
          lines.append(store.output.appending(path: filename).path)
        }
        if review.plan.actionable { lines.append("Approval: \(review.plan.approval)") }
        return lines.joined(separator: "\n")
      })
  }
}

struct Push: ParsableCommand {
  static let configuration = CommandConfiguration(
    abstract: "Apply a reviewed plan to its fixture destination.")
  @OptionGroup var options: Options
  @OptionGroup var selection: Selection
  @Option(help: "Approval digest from the matching plan.")
  var approve: String

  func run() throws {
    try options.run(
      { try $0.push(selection.example, to: selection.remote, approval: approve) },
      render: {
        receipt, _ in
        receipt.summary
      })
  }
}

struct History: ParsableCommand {
  static let configuration = CommandConfiguration(abstract: "Show the last 100 fixture receipts.")
  @OptionGroup var options: Options

  func run() throws {
    try options.run(
      { try $0.history() },
      render: { receipts, _ in
        receipts.isEmpty ? "No pushes yet." : receipts.map(\.summary).joined(separator: "\n")
      })
  }
}

private func maskSummary(_ rules: [[String]]) -> [String] {
  rules.enumerated().map { index, versions in
    "Mask \(index + 1) · " + versions.joined(separator: ", ")
  }
}

extension Receipt {
  var summary: String {
    let details =
      "#\(id) · \(remote.rawValue) · \(outcome.rawValue) · \(payloadExpired ? "Content expired" : masked) · \(replacements) masked · \(rule)"
    return ([details] + maskSummary(maskRules)).joined(separator: "\n")
  }
}

struct Samples: ParsableCommand {
  static let configuration = CommandConfiguration(abstract: "List the unmasked fictional inputs.")

  @Flag(help: "Emit machine-readable JSON.")
  var json = false

  func run() throws {
    if json {
      let values = Dictionary(uniqueKeysWithValues: Example.allCases.map { ($0.rawValue, $0.text) })
      let encoder = JSONEncoder()
      encoder.outputFormatting = .sortedKeys
      print(String(decoding: try encoder.encode(values), as: UTF8.self))
    } else {
      for example in Example.allCases { print("\(example.rawValue) · \(example.text)") }
    }
  }
}

struct Prune: ParsableCommand {
  static let configuration = CommandConfiguration(
    abstract:
      "Preview history retention. Supply a reviewed digest to apply it to local receipts only.")

  @OptionGroup var options: Options
  @Option(help: "Apply this exact cleanup preview after revalidation.")
  var approve: String?

  func run() throws {
    try options.run(
      { store in
        if let approve { return try store.cleanup(approval: approve) }
        return try store.cleanupPlan()
      },
      render: { result, _ in
        let summary = result.summary
        return [
          approve == nil ? "Preview only" : "Applied",
          "Keep: \(summary.keep.count)",
          "Metadata only: \(summary.metadataOnly)",
          "Remove: \(summary.remove)",
          "Publication baselines and files are unaffected.",
          "Approval: \(result.approval)",
        ].joined(separator: "\n")
      })
  }
}
