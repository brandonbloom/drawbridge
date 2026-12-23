import Fixtures
import Publication
import Scrubbing
import SwiftUI

private enum Page: Hashable {
  case sample(Example)
  case detector, replay
}

extension Remote {
  var title: String {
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
  @State private var detectorID = BookingReference.rule.id
  @State private var showingSidebar = true

  public init() {}

  fileprivate init(page: Page) {
    _page = State(initialValue: page)
  }

  private var sidebar: some View {
    List(selection: $page) {
      Section("Text samples") {
        ForEach(Example.allCases.filter { $0.calendar == nil }, id: \.self) { sample in
          Label(
            sample.rawValue.capitalized,
            systemImage: sample == .dinner ? "fork.knife" : "airplane"
          )
          .tag(Page.sample(sample))
        }
      }
      Section("Calendar samples") {
        ForEach(Example.allCases.filter { $0.calendar != nil }, id: \.self) { sample in
          Label(
            sample.rawValue.capitalized,
            systemImage: sample == .agenda ? "calendar" : "calendar.badge.clock"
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
    .listStyle(.sidebar)
    .frame(minWidth: 180, idealWidth: 200, maxWidth: 300)
    .safeAreaInset(edge: .bottom) {
      Label("Synthetic data only", systemImage: "testtube.2")
        .font(.callout).foregroundStyle(.secondary).padding()
    }
  }

  public var body: some View {
    // Nesting a history inspector in NavigationSplitView clipped both panes on page changes.
    HSplitView {
      if showingSidebar {
        sidebar
      }
      ZStack {
        switch page {
        case .sample(let sample): publication(sample)
        case .detector: RuleWorkbench(detectorID: detectorID)
        case .replay: ReplayBrowser()
        case nil: ContentUnavailableView("Select a Sample or Tool", systemImage: "sidebar.left")
        }
      }
      .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
      .layoutPriority(1)
      if showingHistory {
        HistoryPanel(history: $history, store: store, busy: busy)
          .frame(minWidth: 220, idealWidth: 275, maxWidth: 380)
      }
    }
    .toolbar {
      ToolbarItem(placement: .navigation) {
        Button("Toggle Sidebar", systemImage: "sidebar.left") { showingSidebar.toggle() }
          .keyboardShortcut("s", modifiers: [.control, .command])
      }
      ToolbarItemGroup {
        if case .sample = page {
          Button("Refresh", systemImage: "arrow.clockwise") { Task { await refresh() } }
            .disabled(busy)
          Button("History", systemImage: "clock.arrow.circlepath") { showingHistory.toggle() }
        }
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
              rule: review.rule, stage: $stage, maskRules: review.maskRules
            ) { id in
              detectorID = id
              page = .detector
            }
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

#Preview("Sync Replay with sidebar") {
  InspectorView(page: .replay).frame(width: 800, height: 560)
}
