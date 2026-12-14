import DevKitCore
import SwiftUI

/// Dedicated Request + Response workbench for HTTP Client.
struct HttpClientWorkspaceView<T: ToolModule, OutputBody: View, OutputActions: View>: View {
  @Bindable var session: ToolSession<T>
  let resultStatus: PaneStatus
  let resultUsesEditor: Bool
  let outputCharacterCount: Int
  var editingBegan: () -> Void = {}
  var editorState: EditorViewState? = nil
  @ViewBuilder let outputActions: () -> OutputActions
  @ViewBuilder let outputBody: () -> OutputBody

  @State private var requestTab = "headers"
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var methodField: OptionField<T.Options>? { T.fields.first { $0.id == "method" } }
  private var headersField: OptionField<T.Options>? { T.fields.first { $0.id == "headers" } }

  private var methodBinding: Binding<String> {
    Binding(
      get: { methodField?.read(session.options) ?? "GET" },
      set: { methodField?.write(&session.options, $0) }
    )
  }

  private var headersBinding: Binding<String> {
    Binding(
      get: { headersField?.read(session.options) ?? "{}" },
      set: { headersField?.write(&session.options, $0) }
    )
  }

  private var headerCount: Int {
    guard let data = headersBinding.wrappedValue.data(using: .utf8),
      let obj = try? JSONSerialization.jsonObject(with: data)
    else { return 0 }
    if let arr = obj as? [[String: Any]] { return arr.count }
    if let dict = obj as? [String: Any] { return dict.count }
    return 0
  }

  private func methodColor(_ method: String) -> Color {
    switch method {
    case "GET": .green
    case "POST": .blue
    case "PUT": .orange
    case "PATCH": .purple
    case "DELETE": .red
    default: .secondary
    }
  }

  var body: some View {
    VStack(spacing: WorkspaceMetrics.paneGap) {
      requestBar
      WorkspacePaneDeck(
        roles: [.input, .output],
        visible: [.input, .output],
        titles: [.input: L10n.tr("Request"), .output: session.presentation.outputTitle],
        symbols: [.input: "paperplane", .output: "arrow.down.doc"],
        initialFraction: 0.45
      ) { role in
        if role == .input {
          requestPaneActions
        } else {
          outputActions()
        }
      } pane: { role in
        if role == .input {
          requestPaneContent
        } else {
          responsePaneContent
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  private var requestBar: some View {
    HStack(spacing: 8) {
      if let methodField, case .choice(let methods) = methodField.kind {
        Menu {
          Picker(methodField.label, selection: methodBinding) {
            ForEach(methods, id: \.self) { method in
              Text(method).tag(method)
            }
          }.pickerStyle(.inline).labelsHidden()
        } label: {
          HStack(spacing: 6) {
            Circle().fill(methodColor(methodBinding.wrappedValue)).frame(width: 7, height: 7)
            Text(methodBinding.wrappedValue)
              .font(.system(size: 12, weight: .semibold, design: .monospaced))
              .foregroundStyle(methodColor(methodBinding.wrappedValue))
          }
          .padding(.horizontal, 10).padding(.vertical, 5)
          .background(methodColor(methodBinding.wrappedValue).opacity(0.1), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
          .animation(StudioMotion.snappy(reduceMotion), value: methodBinding.wrappedValue)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel(methodField.label)
      }

      TextField("https://example.com/api", text: $session.input.text)
        .textFieldStyle(.plain)
        .font(.system(size: 13, weight: .medium, design: .monospaced))
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .onSubmit { session.run() }
        .accessibilityLabel(L10n.tr("Request URL"))

      Button { session.useExample() } label: {
        Label(L10n.tr("Example"), systemImage: "lightbulb")
      }
      .buttonStyle(PaneHeaderButtonStyle())
      .help(L10n.tr("Load Example"))

      Button { session.clearInput() } label: {
        Label(L10n.tr("Clear Input"), systemImage: "trash")
      }
      .labelStyle(.iconOnly)
      .buttonStyle(PaneHeaderButtonStyle(destructive: true))
      .help(L10n.tr("Clear Input"))
    }
    .padding(.horizontal, 14).padding(.vertical, 8)
    .flushWorkbenchRibbon()
  }

  @ViewBuilder private var requestPaneActions: some View {
    SlidingPillBar(
      options: [
        SlidingPillOption(
          id: "headers",
          title: headerCount > 0 ? L10n.tr("Headers") + " (\(headerCount))" : L10n.tr("Headers"),
          symbol: "list.bullet.rectangle",
          tint: .cyan
        ),
        SlidingPillOption(
          id: "body",
          title: L10n.tr("Request Body"),
          symbol: "doc.plaintext",
          tint: .cyan
        ),
      ],
      selection: $requestTab,
      compact: true
    )
    if requestTab == "body" {
      Button {
        if let text = NSPasteboard.general.string(forType: .string) {
          session.input.secondary = text
          session.refreshLayout()
        }
      } label: {
        Label(L10n.tr("Paste"), systemImage: "doc.on.clipboard")
      }
      .help(L10n.tr("Paste Text"))
    }
  }

  @ViewBuilder private var requestPaneContent: some View {
    if requestTab == "headers" {
      ScrollView {
        KeyValueEditor(text: headersBinding, kind: .headers)
          .padding(14)
      }
    } else {
      CodeEditor(
        text: $session.input.secondary,
        label: L10n.tr("Request Body"),
        language: .json,
        contentSettled: session.refreshLayout,
        editingBegan: editingBegan,
        state: editorState
      )
    }
  }

  private var responsePaneContent: some View {
    VStack(spacing: 0) {
      if let error = session.error {
        ResultReportView(report: ResultReport("failure", L10n.tr("Could Not Complete Processing"), error))
        WorkspaceEmptyState(
          title: L10n.tr("Correct the input and run again"),
          detail: L10n.tr("Your input has been preserved."),
          symbol: "network.slash",
          tint: .secondary
        ) { EmptyView() }
      } else if let output = session.output {
        if !session.current { StaleResultBanner() }
        responseStatusStrip(output)
        if let report = output.report { ResultReportView(report: report) }
        outputBody().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      } else {
        WorkspaceEmptyState(
          title: session.bridge.running ? L10n.tr("Sending Request…") : L10n.tr("Results Will Appear Here"),
          detail: session.bridge.running
            ? L10n.tr("Click Cancel at the top to stop processing.")
            : L10n.tr("When the input is ready, click “\(session.presentation.action)” at the top"),
          symbol: "paperplane",
          tint: .cyan
        ) { EmptyView() }
      }

      if !resultUsesEditor {
        PaneFooterBar {
          PaneStatusLabel(status: resultStatus)
        } trailing: {
          if session.error == nil, outputCharacterCount > 0 {
            Text(L10n.tr("Characters: \(outputCharacterCount)")).monospacedDigit()
          }
        }
      }
    }
    .id(session.completedRun)
  }

  @ViewBuilder private func responseStatusStrip(_ output: ToolOutput) -> some View {
    let statusText = output.rows.first { $0.label == L10n.tr("Status") }?.value ?? ""
    let durationText = output.rows.first { $0.label == L10n.tr("Duration") }?.value ?? ""
    let code = Int(statusText.split(separator: " ").first ?? "") ?? 0
    let badgeTint: Color = (200..<300).contains(code) ? .green
      : (300..<400).contains(code) ? .blue
      : (400..<500).contains(code) ? .orange
      : code >= 500 ? .red : .secondary
    let byteCount = output.artifacts.first?.data.count ?? output.text.utf8.count

    if !statusText.isEmpty {
      HStack(spacing: 10) {
        HStack(spacing: 6) {
          Circle().fill(badgeTint).frame(width: 7, height: 7)
          Text(statusText)
            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(badgeTint)
        }
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(badgeTint.opacity(0.11), in: Capsule())

        if !durationText.isEmpty {
          Label(durationText, systemImage: "clock")
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(.secondary)
        }

        if byteCount > 0 {
          Text(ByteCountFormatter.string(fromByteCount: Int64(byteCount), countStyle: .file))
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(.secondary)
        }
        Spacer()
      }
      .padding(.horizontal, 14).padding(.vertical, 8)
      .background(Color(nsColor: .workspaceSubtleSurface))
      .overlay(alignment: .bottom) { Divider().opacity(0.5) }
    }
  }
}
