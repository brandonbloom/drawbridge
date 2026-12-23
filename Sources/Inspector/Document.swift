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

  private var decisionLabel: String {
    switch example {
    case .availability: "Free intervals only"
    case .agenda: "Notes omitted · Booking reference masked"
    default: masks.isEmpty ? "No matches" : "Booking reference masked"
    }
  }

  private var reason: String {
    switch example {
    case .availability:
      "Overlapping events form one busy interval. Only gaps in the selected window are published. Titles, notes and individual event IDs are excluded."
    case .agenda:
      "Each event keeps its times and title. Notes are excluded before scanning. The title keeps the flight number and masks the booking reference."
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
            HStack {
              Text(rule).font(.caption.monospaced()).foregroundStyle(.secondary)
              Spacer()
              if example != .availability { Button("Inspect Rule…", action: inspectRule) }
            }
          }.padding(.top, 6)
        } label: {
          Label(
            decisionLabel,
            systemImage: masks.isEmpty ? "checkmark.circle" : "eye.slash")
        }
        part(example.calendar == nil ? "Proposed text" : "Proposed iCalendar file · UTC", annotated)
          .environment(
            \.openURL,
            OpenURLAction { url in
              guard url.scheme == "drawbridge-mask" else { return .discarded }
              showingDecision = true
              return .handled
            })

      }
    }
    .onChange(of: stage, initial: true) {
      showingDecision = stage == .detection || (stage == .compare && example.calendar != nil)
    }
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
    rule: Profile.version, stage: .constant(.compare)
  ) {}
  .padding().frame(width: 600, height: 390)
}

#Preview("Availability comparison") {
  if let output = try? Profile.project(.availability).0 {
    ScrollView {
      Document(
        example: .availability, masked: String(decoding: output.bytes, as: UTF8.self),
        masks: [], rule: Example.availability.policy, stage: .constant(.compare)
      ) {}
      .padding()
    }.frame(width: 740, height: 580)
  }
}
