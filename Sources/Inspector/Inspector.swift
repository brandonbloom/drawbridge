import Fixtures
import Publication
import SwiftUI

private enum Stage: String, CaseIterable {
  case source = "Source"
  case detection = "Detection"
  case masked = "Masked"
  case compare = "Compare"
}

private struct Document: View {
  let example: Example
  let masked: String
  let count: Int
  let rule: String
  @State var stage = Stage.masked

  var body: some View {
    VStack(alignment: .leading, spacing: 22) {
      Picker("View", selection: $stage) {
        ForEach(Stage.allCases, id: \.self) { Text($0.rawValue) }
      }
      .pickerStyle(.segmented)
      .labelsHidden()
      if stage == .source || stage == .compare {
        part("Fictional source", example.text)
      }
      if stage != .source {
        part("Proposed text", masked)
      }
      if stage == .detection || stage == .compare {
        Label(
          count == 0 ? "No matching codes" : "Booking reference replaced with •••",
          systemImage: "text.magnifyingglass")
        Text(rule).font(.body.monospaced()).foregroundStyle(.secondary)
      }
      Spacer()
    }
  }

  private func annotated(_ value: String) -> AttributedString {
    var text = AttributedString(value)
    if stage == .compare || stage == .detection, let range = text.range(of: "•••") {
      text[range].backgroundColor = .orange.opacity(0.25)
      text[range].underlineStyle = .single
    }
    return text
  }

  private func part(_ caption: String, _ value: String) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(caption).font(.headline).foregroundStyle(.secondary)
      Text(annotated(value)).font(.title3.monospaced()).textSelection(.enabled)
    }
    .padding(18)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.background, in: RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).stroke(.quaternary))
  }
}

public struct InspectorView: View {
  @State private var example = Example.flight
  @State private var remote = Remote.discard
  @State private var store: Workspace?
  @State private var review: Review?
  @State private var history: [Receipt] = []
  @State private var feedback = ""
  @State private var showingHistory = false
  @State private var busy = false

  public init() {}

  public var body: some View {
    NavigationSplitView {
      List {
        Section("Fictional samples") {
          Picker("Example", selection: $example) {
            ForEach(Example.allCases, id: \.self) { value in
              Label(
                value.rawValue.capitalized,
                systemImage: value == .dinner ? "fork.knife" : "airplane"
              )
              .tag(value)
            }
          }
          .labelsHidden().pickerStyle(.inline)
        }
        Section("Destination") {
          Picker("Destination", selection: $remote) {
            Label("Discard", systemImage: "circle.dashed").tag(Remote.discard)
            Label("Folder", systemImage: "folder").tag(Remote.folder)
          }
          .labelsHidden().pickerStyle(.inline)
        }
      }
      .disabled(busy)
      .navigationSplitViewColumnWidth(min: 180, ideal: 200)
      .safeAreaInset(edge: .bottom) {
        Label("Synthetic data only", systemImage: "testtube.2")
          .font(.callout).foregroundStyle(.secondary).padding()
      }
    } detail: {
      VStack(alignment: .leading, spacing: 18) {
        if let review, review.example == example, review.plan.remote == remote.rawValue {
          HStack {
            Text(example.rawValue.capitalized).font(.largeTitle.bold())
            Spacer()
            Label(review.plan.change.rawValue.capitalized, systemImage: "doc.text")
          }
          Document(
            example: example, masked: review.masked, count: review.replacements, rule: review.rule)
          Text(
            remote == .discard
              ? "Simulates delivery. No file is published."
              : "Creates an immutable file in the app’s development folder."
          )
          .foregroundStyle(.secondary)
          if remote == .folder, let store {
            Text(store.output.appending(path: Folder.name(for: review.plan.revision)).path)
              .font(.caption.monospaced()).textSelection(.enabled)
          }
          Divider()
          HStack {
            Text(
              review.plan.change == .conflict
                ? "Unexpected file. Nothing will be overwritten." : feedback)
            Spacer()
            Button(remote == .discard ? "Approve Simulation" : "Approve Export") {
              Task { await refresh(approval: review.plan.approval) }
            }
            .disabled(busy || !review.plan.actionable)
          }
        } else if !feedback.isEmpty && !busy {
          Text(feedback)
        } else {
          ProgressView()
        }
      }
      .padding(24)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .navigationTitle("Drawbridge Dev")
      .toolbar {
        Button("Refresh", systemImage: "arrow.clockwise") { Task { await refresh() } }
          .disabled(busy)
        Button("History", systemImage: "clock.arrow.circlepath") { showingHistory.toggle() }
      }
      .inspector(isPresented: $showingHistory) {
        List(history) { receipt in
          VStack(alignment: .leading, spacing: 6) {
            Text("#\(receipt.id) · \(receipt.outcome.rawValue.capitalized)").bold()
            Text(receipt.masked)
            Text("\(receipt.replacements) masked · \(receipt.rule)").font(.caption).foregroundStyle(
              .secondary)
          }.padding(.vertical, 6)
        }
        .overlay { if history.isEmpty { Text("No pushes yet").foregroundStyle(.secondary) } }
        .inspectorColumnWidth(min: 200, ideal: 260, max: 360)
      }
    }
    .frame(minWidth: 760, minHeight: 500)
    .task { await refresh() }
    .onChange(of: example) { Task { await refresh() } }
    .onChange(of: remote) { Task { await refresh() } }
  }

  private func refresh(approval: String? = nil) async {
    guard !busy else { return }
    busy = true
    defer { busy = false }
    let sample = example
    let target = remote
    let current = store
    do {
      let (workspace, next, receipts, message) = try await Task.detached {
        let workspace = try current ?? Workspace.development()
        var message = ""
        if let approval {
          let result = try workspace.push(sample, to: target, approval: approval)
          message = "Receipt #\(result.id) · \(result.outcome.rawValue.capitalized)"
        }
        return (workspace, try workspace.plan(sample, to: target), try workspace.history(), message)
      }.value
      store = workspace
      review = next
      history = receipts
      feedback = message
    } catch {
      review = nil
      feedback = "Couldn’t complete the operation. Refresh to check the latest plan."
    }
  }
}

#Preview("Flight review") {
  Document(
    example: .flight, masked: "2–3 PM · Flight UA123 · Confirmation •••",
    count: 1, rule: Profile.version, stage: .compare
  )
  .padding().frame(width: 600, height: 390)
}
