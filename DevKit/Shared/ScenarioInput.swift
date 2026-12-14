import DevKitCore
import SwiftUI

/// Pane-local actions. Core task parameters live above both editor panes.
struct ScenarioInputActions<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  private var form: ToolPresentation { session.presentation }
  var body: some View {
    if form.control != .generator {
      if !form.isImage && session.inputStyle != .file {
        if !T.example(for: session.options).text.isEmpty {
          Button { session.useExample() } label: {
            Label(L10n.tr("Example"), systemImage: "lightbulb")
          }.help(L10n.tr("Load Example"))
        }
        if ![.pairs, .template].contains(form.control) {
          Button { session.paste() } label: {
            Label(L10n.tr("Paste"), systemImage: "doc.on.clipboard")
          }.help(L10n.tr("Paste Text"))
        }
      }
      if form.isImage {
        Button { session.paste() } label: {
          Label(L10n.tr("Paste Image"), systemImage: "doc.on.clipboard")
        }.help(L10n.tr("Paste Image"))
      }
      if !form.isForm || [.pairs, .template].contains(form.control) {
        Button { session.chooseFile() } label: {
          Label(form.isImage ? L10n.tr("Choose Image") : session.inputStyle == .file ? L10n.tr("Choose File") : L10n.tr("Import"),
            systemImage: form.isImage ? "photo" : "square.and.arrow.down")
        }.help(L10n.tr("Import from File"))
      }
      ToolPaneDivider()
      Button { session.clearInput() } label: {
        Label(L10n.tr("Clear Input"), systemImage: "trash")
      }
      .labelStyle(.iconOnly)
      .buttonStyle(PaneHeaderButtonStyle(destructive: true))
      .help(L10n.tr("Clear Input"))
    } else {
      Button { session.options = T.Options() } label: {
        Label(L10n.tr("Reset"), systemImage: "arrow.counterclockwise")
      }.help(L10n.tr("Restore Default Parameters"))
    }
  }
}

struct ScenarioInput<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  var editingBegan: () -> Void = {}
  var editorState: EditorViewState? = nil
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  private var form: ToolPresentation { session.presentation }
  private var fields: [OptionField<T.Options>] {
    session.visibleFields.filter { $0.id != primaryToolField(T.self)?.id }
  }
  var body: some View {
    VStack(spacing: 0) {
      if let failure = session.importFailure {
        VStack(alignment: .leading, spacing: 8) {
          Label(failure, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
          Button(L10n.tr("Continue with Current Input")) { session.importFailure = nil; session.error = nil; session.statusMessage = "" }
        }.font(.callout).padding(12).frame(maxWidth: .infinity, alignment: .leading)
      }
      if session.input.file != nil || session.inputStyle == .file {
        MediaFileInputPane(session: session)
      } else if session.metadata.id == "qr-code" {
        QrGenerateInputPane(session: session, editingBegan: editingBegan, editorState: editorState)
      } else if form.control == .color {
        ColorStudioInputPane(session: session)
      } else if form.control == .date || form.control == .timestamp || session.metadata.id == "cron" {
        TimeWorkbenchInputPane(session: session)
      } else if form.isForm {
        UtilityInputPane(session: session)
      } else if form.control == .request {
        requestInput
      } else {
        CodeEditor(text: $session.input.text, label: form.inputTitle,
          language: .forTool(session.metadata.id, values: session.optionValues),
          contentSettled: session.refreshLayout, editingBegan: editingBegan, state: editorState)
          .overlay {
            if session.input.text.isEmpty {
              WorkspaceEmptyState(title: L10n.tr("Start with some content"), detail: form.placeholder,
                symbol: session.metadata.symbol, tint: session.metadata.category.tint) {
                HStack(spacing: 8) {
                  if !T.example(for: session.options).text.isEmpty {
                    Button { session.useExample() } label: { Label(L10n.tr("Load Example"), systemImage: "lightbulb") }
                  }
                  Button { session.paste() } label: { Label(L10n.tr("Paste"), systemImage: "doc.on.clipboard") }
                  Button { session.chooseFile() } label: { Label(L10n.tr("Import File"), systemImage: "square.and.arrow.down") }
                }
              }.padding(.bottom, 28)
            }
          }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .animation(WorkspaceMotion.layout(reduceMotion: reduceMotion), value: session.operation)
      .animation(WorkspaceMotion.layout(reduceMotion: reduceMotion), value: session.input.file != nil)
      .animation(WorkspaceMotion.layout(reduceMotion: reduceMotion), value: session.timestampSource)
      .onDrop(of: [.fileURL], isTargeted: nil) { providers in
        guard let provider = providers.first else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
          if let url { Task { @MainActor in session.loadFile(url) } }
        }
        return true
      }
  }
  private var requestInput: some View {
    VStack(alignment: .leading, spacing: 0) {
      TextField("https://example.com/api", text: $session.input.text).textFieldStyle(.roundedBorder)
        .accessibilityLabel(L10n.tr("Request URL")).padding(16)
      ScrollView { ToolParameterFields(options: $session.options, fields: fields).padding(.horizontal, 16).padding(.bottom, 12) }
        .frame(height: 155)
      Divider()
      Text(L10n.tr("Request Body")).font(.caption).foregroundStyle(.secondary).padding(.horizontal, 16).padding(.top, 10)
      CodeEditor(text: $session.input.secondary, label: L10n.tr("Request Body"), contentSettled: session.refreshLayout, editingBegan: editingBegan, state: editorState)
    }
  }
}
