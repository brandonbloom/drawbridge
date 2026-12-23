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
  let inspectRule: () -> Void
  @State private var showingDecision = false

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      Picker("View", selection: $stage) {
        ForEach(Stage.allCases, id: \.self) { Text($0.rawValue) }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      if stage == .source || stage == .compare {
        part("Fictional source", AttributedString(example.text))
      }
      if stage != .source {
        part("Proposed text", annotated)
          .environment(
            \.openURL,
            OpenURLAction { url in
              guard url.scheme == "drawbridge-mask" else { return .discarded }
              showingDecision = true
              return .handled
            })
        DisclosureGroup(isExpanded: $showingDecision) {
          VStack(alignment: .leading, spacing: 8) {
            Text(
              masks.isEmpty
                ? "Title passes through unchanged."
                : "The flight number stays visible. Only the booking reference is replaced.")
            HStack {
              Text(rule).font(.caption.monospaced()).foregroundStyle(.secondary)
              Spacer()
              Button("Inspect Rule…", action: inspectRule)
            }
          }.padding(.top, 6)
        } label: {
          Label(
            masks.isEmpty ? "No matches" : "Booking reference masked",
            systemImage: masks.isEmpty ? "checkmark.circle" : "eye.slash")
        }
      }
    }
    .onChange(of: stage) { showingDecision = stage == .detection }
    .onChange(of: example) { showingDecision = false }
  }

  private var annotated: AttributedString {
    let bytes = Array(masked.utf8)
    var cursor = 0
    var output = AttributedString()
    for span in masks {
      guard span.lowerBound >= cursor, span.upperBound <= bytes.count else {
        return AttributedString(masked)
      }
      output += AttributedString(String(decoding: bytes[cursor..<span.lowerBound], as: UTF8.self))
      var marker = AttributedString(String(decoding: bytes[span], as: UTF8.self))
      marker.link = URL(string: "drawbridge-mask://decision")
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
      Text(value).font(.title3.monospaced()).textSelection(.enabled)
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
    rule: Profile.version, stage: .constant(.compare)
  ) {}
  .padding().frame(width: 600, height: 390)
}
