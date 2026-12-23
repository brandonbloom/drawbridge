import Publication
import SwiftUI

struct ReplayBrowser: View {
  @State private var scenario = ReplayScenario.lateAck

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Sync Replay").font(.largeTitle.bold())
      Text("Follow a simulated delivery one event at a time. No files are changed.")
        .foregroundStyle(.secondary)
      Picker("Scenario", selection: $scenario) {
        ForEach(ReplayScenario.allCases, id: \.self) { Text($0.title) }
      }
      Timeline(steps: scenario.replay()).id(scenario)
    }.padding(24)
  }
}

private struct Timeline: View {
  let steps: [ReplayStep]
  @State private var index = 0

  var body: some View {
    let current = steps[index]
    VStack(alignment: .leading, spacing: 16) {
      ScrollViewReader { proxy in
        ScrollView {
          VStack(alignment: .leading, spacing: 2) {
            ForEach(steps.indices, id: \.self) { offset in
              let step = steps[offset]
              Button {
                index = offset
              } label: {
                HStack {
                  Text("\(step.number)").font(.body.monospacedDigit()).foregroundStyle(.secondary)
                  Text(step.event)
                  Spacer()
                  Text(step.key).font(.caption.monospaced()).foregroundStyle(.secondary)
                }
                .padding(10).contentShape(Rectangle())
                .background(
                  index == offset ? Color.accentColor.opacity(0.16) : Color.clear,
                  in: RoundedRectangle(cornerRadius: 8))
              }
              .buttonStyle(.plain)
              .accessibilityAddTraits(offset == index ? .isSelected : [])
              .id(offset)
            }
          }
        }
        .onChange(of: index) { proxy.scrollTo(index) }
      }
      HStack {
        Button("Previous", systemImage: "chevron.left") { index -= 1 }.disabled(index == 0)
        Button("Next", systemImage: "chevron.right") { index += 1 }.disabled(
          index == steps.count - 1)
        Spacer()
        Text("Step \(current.number) of \(steps.count)").foregroundStyle(.secondary)
      }
      GroupBox {
        VStack(alignment: .leading, spacing: 8) {
          HStack {
            Text(
              current.decision.rawValue == "externalEdit"
                ? "External edit" : current.decision.rawValue.capitalized
            )
            .font(.headline)
            Spacer()
            Text(current.acknowledged ? "Acknowledged" : "No acknowledgment")
              .foregroundStyle(.secondary)
          }
          Text(current.explanation).fixedSize(horizontal: false, vertical: true)
        }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }
}

#Preview("Late acknowledgment") {
  ReplayBrowser().frame(width: 620, height: 570)
}
