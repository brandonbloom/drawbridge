import Fixtures
import Publication
import SwiftUI

struct HistoryPanel: View {
  @Binding var history: [Receipt]
  let store: Workspace?
  let busy: Bool
  @State private var selected: Receipt?
  @State private var previewing = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("Receipts").font(.headline).padding()
      List(history) { receipt in
        DisclosureGroup {
          VStack(alignment: .leading, spacing: 6) {
            Text(receipt.recordedAt, format: .dateTime.month().day().year().hour().minute())
            if receipt.payloadExpired {
              Label("Content expired", systemImage: "clock")
            } else {
              Button("Review Snapshot…") { selected = receipt }
            }
            Text("\(receipt.replacements) masked · \(receipt.key)").font(.caption)
            ForEach(receipt.maskRules.indices, id: \.self) { index in
              Text("Mask \(index + 1) · " + receipt.maskRules[index].joined(separator: ", "))
                .font(.caption.monospaced())
            }
            if receipt.maskRules.isEmpty {
              Text(receipt.rule).font(.caption.monospaced())
            }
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
      Divider()
      Button("Preview Cleanup…") { previewing = true }
        .padding().disabled(busy || store == nil)
    }
    .sheet(item: $selected) { receipt in
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Text("Receipt #\(receipt.id) · \(receipt.remote.title)").font(.title2.bold())
          Spacer()
          Button("Done") { selected = nil }.keyboardShortcut(.defaultAction)
        }
        Text(receipt.rule).font(.caption.monospaced()).foregroundStyle(.secondary)
        Divider()
        ScrollView([.horizontal, .vertical]) {
          Text(Document.annotated(receipt.masked, masks: receipt.masks))
            .font(.body.monospaced()).textSelection(.enabled).fixedSize()
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        Divider()
        Text(receipt.outputName ?? receipt.revision).font(.caption.monospaced())
          .foregroundStyle(.secondary).textSelection(.enabled)
      }.padding(24).frame(width: 620, height: 460)
    }
    .sheet(isPresented: $previewing) {
      if let store {
        CleanupSheet(store: store, history: $history)
      }
    }
  }
}

private struct CleanupSheet: View {
  let store: Workspace
  @Binding var history: [Receipt]
  @Environment(\.dismiss) private var dismiss
  @State private var preview: Cleanup?
  @State private var failed = false
  @State private var working = false

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Clean Up Receipt History").font(.title2.bold())
      Text("Applies to all local fixture receipts. Exported files and sync baselines stay intact.")
      if let preview {
        RetentionSummary(plan: preview.summary)
      } else if failed {
        Label(
          "History may have changed. Review a new preview.", systemImage: "exclamationmark.triangle"
        )
      } else {
        ProgressView()
      }
      HStack {
        Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
        Spacer()
        if let preview {
          Button("Apply Cleanup", role: .destructive) {
            Task { await load(approval: preview.approval) }
          }
          .disabled(preview.summary.metadataOnly.isEmpty && preview.summary.remove.isEmpty)
        } else if failed {
          Button("Refresh Preview") { Task { await load() } }
        }
      }.disabled(working)
    }
    .padding(24).frame(width: 470)
    .interactiveDismissDisabled(working)
    .task { await load() }
  }

  private func load(approval: String? = nil) async {
    guard !working else { return }
    working = true
    failed = false
    defer { working = false }
    let workspace = store
    do {
      if let approval {
        history = try await Task.detached {
          _ = try workspace.cleanup(approval: approval)
          return try workspace.history()
        }.value
        dismiss()
      } else {
        preview = try await Task.detached { try workspace.cleanupPlan() }.value
      }
    } catch {
      preview = nil
      failed = true
    }
  }
}

private struct RetentionSummary: View {
  let plan: RetentionPlan
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      LabeledContent("Retain", value: "\(plan.keep.count)")
      affected("Metadata only", plan.metadataOnly)
      affected("Remove receipts", plan.remove)
      Divider()
      LabeledContent(
        "Retained size",
        value: ByteCountFormatter.string(
          fromByteCount: Int64(plan.retainedBytes), countStyle: .file))
      if plan.overBudget {
        Label("Required data exceeds the budget.", systemImage: "exclamationmark.triangle")
      }
    }
  }

  private func affected(_ title: String, _ ids: [Int]) -> some View {
    DisclosureGroup {
      ScrollView {
        Text(ids.map { "#\($0)" }.joined(separator: ", ")).font(.caption.monospaced())
          .frame(maxWidth: .infinity, alignment: .leading)
      }.frame(maxHeight: 80)
    } label: {
      LabeledContent(title, value: "\(ids.count)")
    }.disabled(ids.isEmpty)
  }
}

#Preview("Retention summary") {
  RetentionSummary(plan: Retention.preview()).padding(24).frame(width: 470)
}
