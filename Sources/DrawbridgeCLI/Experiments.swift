import ArgumentParser
import Foundation
import Publication
import Scrubbing

extension ReplayScenario: ExpressibleByArgument {}

private func emitJSON(_ value: some Encodable) throws {
  let encoder = JSONEncoder()
  encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
  print(String(decoding: try encoder.encode(value), as: UTF8.self))
}

struct Replay: ParsableCommand {
  static let configuration = CommandConfiguration(
    abstract: "Replay fictional synchronization evidence without opening a store.")

  @Argument(help: "Delivery sequence to examine.")
  var scenario: ReplayScenario = .lateAck
  @Flag(help: "Only show the final decision for each key.")
  var final = false
  @Flag(help: "Emit machine-readable JSON.")
  var json = false

  func run() throws {
    let steps = final ? scenario.final : scenario.replay()
    if json { return try emitJSON(steps) }
    print(scenario.title)
    for step in steps {
      print("\(step.number). \(step.key) · \(step.event)")
      print("   \(step.decision.rawValue) · \(step.explanation)")
    }
  }
}

struct Rules: ParsableCommand {
  static let configuration = CommandConfiguration(
    abstract: "List built-in detectors or test a draft against fictional examples.")

  @Flag(help: "List registered detectors and versions.")
  var list = false
  @Option(help: "Detector ID from --list.")
  var detector = BookingReference.rule.id
  @Option(help: "Accepted code length, from 1 to 32.")
  var length: Int?
  @Option(help: "Literal label before a code. Repeat for multiple labels.")
  var before: [String] = []
  @Option(help: "Reject codes beginning with this prefix.")
  var excludedPrefix: String?
  @Flag(inversion: .prefixedNo, help: "Require a digit in the code.")
  var requireDigit: Bool?
  @Flag(inversion: .prefixedNo, help: "Require an uppercase letter.")
  var requireLetter: Bool?
  @Flag(help: "Emit machine-readable JSON.")
  var json = false

  func run() throws {
    let entries = DetectorRegistry.builtIn.entries
    if list {
      if json { return try emitJSON(entries) }
      for entry in entries { print("\(entry.version) · \(entry.name)") }
      return
    }
    guard var rule = entries.first(where: { $0.id == detector })?.rule else {
      throw ValidationError("Unknown detector. See rules --list.")
    }
    if let length { rule.length = length }
    if let excludedPrefix { rule.excludedPrefix = excludedPrefix }
    if let requireDigit { rule.requireDigit = requireDigit }
    if let requireLetter { rule.requireLetter = requireLetter }
    if !before.isEmpty { rule.before = before }
    let report: RuleReport
    do {
      report = try rule.evaluate()
    } catch let error as DetectorError {
      throw ValidationError(error.localizedDescription)
    }
    if json {
      try emitJSON(report)
    } else {
      print("\(rule.id) · draft only")
      for item in report.cases {
        print("\(item.passed ? "PASS" : "FAIL")  \(item.input) → \(item.masked)")
      }
      print("\(report.cases.filter(\.passed).count) of \(report.cases.count) passed")
    }
    if !report.passed { throw ExitCode(1) }
  }
}
