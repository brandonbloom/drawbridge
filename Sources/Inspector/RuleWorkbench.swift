import Scrubbing
import SwiftUI

struct RuleWorkbench: View {
  @State private var rule: DetectorRule
  private let detectors = DetectorRegistry.builtIn.entries

  init(detectorID: String = BookingReference.rule.id) {
    _rule = State(
      initialValue: DetectorRegistry.builtIn.entries.first { $0.id == detectorID }?.rule
        ?? BookingReference.rule)
  }

  private var selected: RegisteredDetector {
    detectors.first { $0.id == rule.id }!
  }

  private var labels: Binding<String> {
    Binding(
      get: { rule.before.joined(separator: ",") },
      set: { rule.before = $0.components(separatedBy: ",") }
    )
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("Rule Workbench").font(.largeTitle.bold())
        Spacer()
        Button("Reset") { rule = selected.rule }.disabled(rule == selected.rule)
      }
      HStack {
        Picker(
          "Detector",
          selection: Binding(
            get: { rule.id },
            set: { id in
              if let entry = detectors.first(where: { $0.id == id }) { rule = entry.rule }
            }
          )
        ) {
          ForEach(detectors) { entry in Text(entry.name).tag(entry.id) }
        }
        .fixedSize()
        Spacer()
        Text(selected.version).font(.caption.monospaced()).foregroundStyle(.secondary)
      }
      Text("Draft only. Switching detectors discards changes.").foregroundStyle(.secondary)
      ScrollView {
        VStack(alignment: .leading, spacing: 8) {
          GroupBox {
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
              GridRow {
                Text("Before").foregroundStyle(.secondary)
                TextField("Comma-separated labels", text: labels)
                  .font(.body.monospaced()).textFieldStyle(.roundedBorder)
                  .accessibilityLabel("Comma-separated labels")
                  .help("Separate literal labels with commas. Spaces are significant.")
              }
              GridRow {
                Text("Code").foregroundStyle(.secondary)
                Stepper(value: $rule.length, in: 1...32) {
                  Text("[A-Z0-9]{\(rule.length)}").font(.body.monospaced())
                }
              }
              GridRow {
                Text("After").foregroundStyle(.secondary)
                Text(rule.after).font(.body.monospaced())
              }
              GridRow {
                Text("Require").foregroundStyle(.secondary)
                HStack {
                  Toggle("Digit", isOn: $rule.requireDigit)
                  Toggle("Letter", isOn: $rule.requireLetter)
                }
              }
              GridRow {
                Text("Exclude prefix").foregroundStyle(.secondary)
                TextField("Optional", text: $rule.excludedPrefix)
                  .textFieldStyle(.roundedBorder).font(.body.monospaced())
                  .accessibilityLabel("Excluded prefix")
              }
            }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
          }
          switch Result(catching: { try rule.evaluate() }) {
          case .success(let report):
            let passing = report.cases.filter(\.passed).count
            Text("Examples · \(passing) of \(report.cases.count) passed").font(.headline)
            ForEach(report.cases.indices, id: \.self) { index in
              let item = report.cases[index]
              HStack(alignment: .top, spacing: 10) {
                Image(
                  systemName: item.passed
                    ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                )
                .foregroundStyle(item.passed ? Color.green : Color.orange)
                .accessibilityLabel(item.passed ? "Passed" : "Failed")
                VStack(alignment: .leading, spacing: 4) {
                  Text(item.input).font(.body.monospaced())
                  if item.input != item.masked {
                    Text(item.masked).font(.body.monospaced()).foregroundStyle(.secondary)
                  }
                  if !item.passed {
                    Text(
                      "Expected \(item.expected.isEmpty ? "no match" : item.expected) · Found \(item.actual.isEmpty ? "no match" : item.actual)"
                    )
                    .font(.caption.bold())
                  }
                }
              }
              Divider()
            }
          case .failure(let error):
            Label(error.localizedDescription, systemImage: "exclamationmark.triangle")
              .foregroundStyle(.orange)
          }
        }.padding(.top, 8)
      }
    }.padding(24)
  }
}

#Preview("Rule workbench") {
  RuleWorkbench().frame(width: 720, height: 590)
}
