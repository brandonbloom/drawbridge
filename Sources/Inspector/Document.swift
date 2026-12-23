import Fixtures
import Scrubbing
import SwiftUI

enum Stage: String, CaseIterable {
  case source = "Source"
  case detection = "Detection"
  case masked = "Masked"
  case compare = "Compare"
}

struct Document: View {
  let example: Example
  let masked: String
  let masks: [Range<Int>]
  let rule: String
  @Binding var stage: Stage
  let maskRules: [[String]]
  let inspectRule: (String) -> Void
  @State private var showingDecision = false
  @State private var selected: Finding?

  private struct Finding: Identifiable {
    let id: Int
    let versions: [String]
    let excerpt: String
  }

  private var findings: [Finding] {
    let bytes = Array(masked.utf8)
    return zip(masks, maskRules).enumerated().compactMap { offset, item in
      let (span, versions) = item
      guard span.lowerBound >= 0, span.upperBound <= bytes.count else { return nil }
      let start = bytes[..<span.lowerBound].lastIndex(of: 10).map { $0 + 1 } ?? 0
      let line = bytes[start...].prefix { $0 != 13 && $0 != 10 }
      return Finding(id: offset, versions: versions, excerpt: String(decoding: line, as: UTF8.self))
    }
  }

  private var decisionLabel: String {
    switch example {
    case .availability: "Free intervals only"
    case .agenda: "Notes omitted · \(masks.count) codes masked"
    default: masks.isEmpty ? "No matches" : "Booking reference masked"
    }
  }

  private var reason: String {
    switch example {
    case .availability:
      "Overlapping events form one busy interval. Only gaps in the selected window are published. Titles, notes and individual event IDs are excluded."
    case .agenda:
      "Only times and scrubbed titles are included. Notes are excluded before scanning."
    default:
      masks.isEmpty
        ? "Title passes through unchanged."
        : "The flight number stays visible. Only the booking reference is replaced."
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      Picker("View", selection: $stage) {
        ForEach(Stage.allCases, id: \.self) { Text($0.rawValue) }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      if stage == .source || stage == .compare {
        part(
          example.calendar == nil ? "Fictional source" : "Fictional events · UTC",
          AttributedString(example.text))
      }
      if stage != .source {
        DisclosureGroup(isExpanded: $showingDecision) {
          VStack(alignment: .leading, spacing: 8) {
            Text(reason)
            ForEach(findings) { finding in
              HStack {
                Text(finding.excerpt).font(.body.monospaced())
                Spacer()
                inspectButtons(finding)
              }
            }
            Text(rule).font(.caption.monospaced()).foregroundStyle(.secondary)
          }.padding(.top, 6)
        } label: {
          Label(
            decisionLabel,
            systemImage: masks.isEmpty ? "checkmark.circle" : "eye.slash")
        }
        part(
          example.calendar == nil ? "Proposed text" : "Proposed iCalendar file · UTC",
          Self.annotated(masked, masks: masks, interactive: true)
        )
        .environment(
          \.openURL,
          OpenURLAction { url in
            guard url.scheme == "drawbridge-mask", let index = Int(url.lastPathComponent),
              let finding = findings.first(where: { $0.id == index })
            else { return .discarded }
            selected = finding
            return .handled
          })

      }
    }
    .sheet(item: $selected) { finding in
      VStack(alignment: .leading, spacing: 16) {
        Label("Mask \(finding.id + 1) of \(masks.count)", systemImage: "eye.slash").font(.headline)
        Text(finding.excerpt).font(.body.monospaced()).textSelection(.enabled)
        Text(reason).foregroundStyle(.secondary)
        ForEach(finding.versions, id: \.self) { version in
          Text(version).font(.caption.monospaced())
        }
        HStack {
          inspectButtons(finding)
          Spacer()
          Button("Done") { selected = nil }.keyboardShortcut(.defaultAction)
        }
      }.padding(24).frame(width: 460)
    }
    .onChange(of: stage, initial: true) {
      showingDecision = stage == .detection || (stage == .compare && example.calendar != nil)
    }
    .onChange(of: example) { showingDecision = false }
  }

  @ViewBuilder private func inspectButtons(_ finding: Finding) -> some View {
    ForEach(finding.versions, id: \.self) { version in
      if let entry = DetectorRegistry.builtIn.entries.first(where: { $0.version == version }) {
        Button(entry.name + "…") {
          selected = nil
          inspectRule(entry.id)
        }.help("Inspect rule in the workbench")
      }
    }
  }

  static func annotated(_ masked: String, masks: [Range<Int>], interactive: Bool = false)
    -> AttributedString
  {
    let bytes = Array(masked.utf8)
    var cursor = 0
    var output = AttributedString()
    for (offset, span) in masks.enumerated() {
      guard span.lowerBound >= cursor, span.upperBound <= bytes.count else {
        return AttributedString(masked)
      }
      output += AttributedString(String(decoding: bytes[cursor..<span.lowerBound], as: UTF8.self))
      var marker = AttributedString(String(decoding: bytes[span], as: UTF8.self))
      if interactive { marker.link = URL(string: "drawbridge-mask://decision/\(offset)") }
      marker.backgroundColor = .orange.opacity(0.25)
      marker.underlineStyle = .single
      output += marker
      cursor = span.upperBound
    }
    output += AttributedString(String(decoding: bytes[cursor...], as: UTF8.self))
    return output
  }

  private func part(_ caption: String, _ value: AttributedString) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(caption).font(.headline).foregroundStyle(.secondary)
      if example.calendar != nil {
        ScrollView(.horizontal) {
          Text(value).font(.body.monospaced()).fixedSize().textSelection(.enabled)
        }
      } else {
        Text(value).font(.title3.monospaced()).textSelection(.enabled)
      }
    }
    .padding(18)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.background, in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).stroke(.quaternary))
  }
}

#Preview("Flight review") {
  let output = BookingReference.scrub(Example.flight.text)
  Document(
    example: .flight, masked: output.text, masks: output.masks,
    rule: Profile.version, stage: .constant(.compare), maskRules: [[BookingReference.version]]
  ) { _ in }
  .padding().frame(width: 600, height: 390)
}

#Preview("Availability comparison") {
  if let output = try? Profile.project(.availability).0 {
    ScrollView {
      Document(
        example: .availability, masked: String(decoding: output.bytes, as: UTF8.self),
        masks: [], rule: Example.availability.policy, stage: .constant(.compare), maskRules: []
      ) { _ in }
      .padding()
    }.frame(width: 740, height: 580)
  }
}
