import Fixtures
import Publication
import SwiftUI

private enum Page: Hashable {
  case sample(Example)
  case detector, replay
}

extension Remote {
  fileprivate var title: String {
    switch self {
    case .discard: "Discard"
    case .folder: "Folder"
    case .folderCopy: "Folder · Keep Both"
    }
  }

  fileprivate var explanation: String {
    switch self {
    case .discard: "Simulates delivery and records a local receipt."
    case .folder: "Creates an immutable file. Stops on an unexpected file."
    case .folderCopy: "Preserves a conflicting file and proposes a separate copy."
    }
  }
}

public struct InspectorView: View {
  @State private var page: Page? = .sample(.flight)
  @State private var remote = Remote.discard
  @State private var store: Workspace?
  @State private var review: Review?
  @State private var history: [Receipt] = []
  @State private var feedback = ""
  @State private var showingHistory = false
  @State private var busy = false
  @State private var stage = Stage.masked

  public init() {}

  public var body: some View {
    NavigationSplitView {
      List(selection: $page) {
        Section("Fictional samples") {
          ForEach(Example.allCases, id: \.self) { sample in
            Label(
              sample.rawValue.capitalized,
              systemImage: sample == .dinner ? "fork.knife" : "airplane"
            )
            .tag(Page.sample(sample))
          }
        }
        Section("Tools") {
          Label("Rule Workbench", systemImage: "text.magnifyingglass").tag(Page.detector)
          Label("Sync Replay", systemImage: "clock.arrow.2.circlepath").tag(Page.replay)
        }
      }
      .disabled(busy)
      .navigationSplitViewColumnWidth(min: 180, ideal: 200)
      .safeAreaInset(edge: .bottom) {
        Label("Synthetic data only", systemImage: "testtube.2")
          .font(.callout).foregroundStyle(.secondary).padding()
      }
    } detail: {
      Group {
        switch page {
        case .sample(let sample): publication(sample)
        case .detector: RuleWorkbench()
        case .replay: ReplayBrowser()
        case nil: ContentUnavailableView("Select a Sample or Tool", systemImage: "sidebar.left")
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .navigationTitle("Drawbridge Dev")
      .toolbar {
        if case .sample = page {
          Button("Refresh", systemImage: "arrow.clockwise") { Task { await refresh() } }
            .disabled(busy)
          Button("History", systemImage: "clock.arrow.circlepath") { showingHistory.toggle() }
        }
      }
      .inspector(isPresented: $showingHistory) {
        List(history) { receipt in
          DisclosureGroup {
            VStack(alignment: .leading, spacing: 6) {
              Text(receipt.masked).textSelection(.enabled)
              Text("\(receipt.replacements) masked · \(receipt.rule)").font(.caption)
              Text(receipt.revision).font(.caption.monospaced()).textSelection(.enabled)
            }.foregroundStyle(.secondary)
          } label: {
            VStack(alignment: .leading) {
              Text("#\(receipt.id) · \(receipt.remote.title)").bold()
              Text(receipt.outcome.rawValue.capitalized).foregroundStyle(.secondary)
            }
          }
          .padding(.vertical, 4)
        }
        .overlay { if history.isEmpty { Text("No pushes yet").foregroundStyle(.secondary) } }
        .inspectorColumnWidth(min: 220, ideal: 260, max: 360)
      }
    }
    .frame(minWidth: 760, minHeight: 500)
    .task { await refresh() }
    .onChange(of: page) {
      showingHistory = false
      stage = .masked
      Task { await refresh() }
    }
    .onChange(of: remote) { Task { await refresh() } }
  }

  private func publication(_ sample: Example) -> some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text(sample.rawValue.capitalized).font(.largeTitle.bold())
        Spacer()
        Picker("Destination", selection: $remote) {
          ForEach(Remote.allCases, id: \.self) { Text($0.title) }
        }
        .fixedSize()
        .disabled(busy)
      }
      if let review, review.example == sample, review.plan.remote == remote.rawValue {
        ScrollView {
          VStack(alignment: .leading, spacing: 20) {
            Document(
              example: sample, masked: review.masked, masks: review.masks,
              rule: review.rule, stage: $stage
            ) { page = .detector }
            GroupBox {
              VStack(alignment: .leading, spacing: 8) {
                Label(review.plan.change.rawValue.capitalized, systemImage: "doc.text").bold()
                Text(remote.explanation).foregroundStyle(.secondary)
                if let name = review.outputName, let store {
                  Text(store.output.appending(path: name).path)
                    .font(.caption.monospaced()).textSelection(.enabled)
                }
              }.padding(8).frame(maxWidth: .infinity, alignment: .leading)
            }
          }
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
          .buttonStyle(.borderedProminent)
          .disabled(busy || !review.plan.actionable)
        }
      } else if !feedback.isEmpty && !busy {
        ContentUnavailableView(
          "Plan unavailable", systemImage: "exclamationmark.triangle",
          description: Text(feedback))
      } else {
        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }.padding(24)
  }

  private func refresh(approval: String? = nil) async {
    guard case .sample(let sample) = page, !busy else { return }
    busy = true
    defer { busy = false }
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
      feedback = "Refresh to check the latest plan."
    }
  }
}
