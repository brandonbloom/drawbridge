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
    abstract: "Test a temporary booking reference rule against fictional examples.")

  @Option(help: "Accepted code length, from 1 to 32.")
  var length = BookingReference.rule.length
  @Option(help: "Literal label before a code. Repeat for multiple labels.")
  var before: [String] = []
  @Option(help: "Reject codes beginning with this prefix.")
  var excludedPrefix = BookingReference.rule.excludedPrefix
  @Flag(inversion: .prefixedNo, help: "Require a digit in the code.")
  var requireDigit = true
  @Flag(inversion: .prefixedNo, help: "Require an uppercase letter.")
  var requireLetter = true
  @Flag(help: "Emit machine-readable JSON.")
  var json = false

  func run() throws {
    var rule = BookingReference.rule
    rule.length = length
    rule.excludedPrefix = excludedPrefix
    rule.requireDigit = requireDigit
    rule.requireLetter = requireLetter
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
