import DevKitCore
import SwiftUI

struct ToolWorkspace<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  var detachedPane: DetachedWorkspacePane? = nil
  @State private var availableWidth: CGFloat = 1000
  @State private var viewState: WorkspaceViewState
  private var focusedPane: WorkspacePane {
    get { viewState.focusedPane }
    nonmutating set { viewState.focusedPane = newValue }
  }
  private var display: String {
    get { viewState.display }
    nonmutating set { viewState.display = newValue }
  }
  private var selectedArtifact: Int {
    get { viewState.selectedArtifact }
    nonmutating set { viewState.selectedArtifact = newValue }
  }
  init(session: ToolSession<T>, detachedPane: DetachedWorkspacePane? = nil) {
    self.session = session
    self.detachedPane = detachedPane
    _viewState = State(initialValue: detachedPane == nil ? session.viewState : WorkspaceViewState())
  }
  @AppStorage("editorFontSize") private var fontSize = 13.0
  @Environment(\.workspaceActive) private var workspaceActive
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage(FavoriteTools.key) private var favorites = FavoriteTools.defaults
  @State private var copyToastVisible = false
  @State private var copyToastTask: Task<Void, Never>?
  private var form: ToolPresentation { session.presentation }
  private var paired: Bool { session.inputStyle == .pair && !session.metadata.network }
  private var mode: WorkspaceLayoutMode { session.layoutPolicy.mode(width: availableWidth) }
  private var roles: [WorkspacePane] { paired ? [.input, .secondary, .output] : [.input, .output] }
  private var inputLanguage: SyntaxLanguage { .forTool(session.metadata.id, values: session.optionValues) }
  private var outputLanguage: SyntaxLanguage {
    if session.metadata.id == "http-client", let mime = session.output?.artifacts.first?.mime {
      return .forMIME(mime)
    }
    return .forTool(session.metadata.id, values: session.optionValues, output: true)
  }
  private var formats: [WorkspacePane: String] {
    var labels: [WorkspacePane: String] = [:]
    if inputLanguage != .automatic && inputLanguage != .plain {
      labels[.input] = inputLanguage.title
      if paired { labels[.secondary] = inputLanguage.title }
    }
    return labels
  }
  private var resultStatus: PaneStatus {
    if session.bridge.running {
      return PaneStatus(title: session.status.hasPrefix(L10n.tr("Read")) ? session.status : L10n.tr("Processing"), symbol: "hourglass", tint: .blue)
    }
    if let error = session.error {
      return PaneStatus(title: L10n.tr("Needs Review"), symbol: "exclamationmark.circle", tint: .red, detail: error)
    }
    if session.status.hasPrefix(L10n.tr("Copied")) || session.status.hasPrefix(L10n.tr("Exported")) {
      return PaneStatus(title: session.status, symbol: "checkmark.circle", tint: .green, detail: session.status)
    }
    if !session.status.isEmpty && ![L10n.tr("Completed"), L10n.tr("Content changed. Run again to update the result."), L10n.tr("Processing…")].contains(session.status) {
      return PaneStatus(title: session.status, symbol: "info.circle", tint: .secondary, detail: session.status)
    }
    guard session.output != nil else { return PaneStatus(title: L10n.tr("Ready to Generate"), symbol: "text.alignleft", tint: .secondary) }
    if session.current, let report = session.output?.report {
      return PaneStatus(title: report.state == "failure" ? L10n.tr("Failed") : report.state == "warning" ? L10n.tr("Please Review") : report.state == "difference" ? L10n.tr("Differences Found") : L10n.tr("Passed"),
        symbol: ["failure", "warning"].contains(report.state) ? "exclamationmark.circle" : report.state == "difference" ? "plusminus.circle" : "checkmark.circle",
        tint: report.state == "failure" ? .red : ["difference", "warning"].contains(report.state) ? .orange : .green, elapsed: elapsedLabel(session.elapsed))
    }
    return session.current
      ? PaneStatus(title: L10n.tr("Completed"), symbol: "checkmark.circle", tint: .green, elapsed: elapsedLabel(session.elapsed))
      : PaneStatus(title: L10n.tr("Needs Update"), symbol: "arrow.trianglehead.clockwise", tint: .orange)
  }
  private var visible: [WorkspacePane] {
    if let detachedPane {
      switch detachedPane {
      case .input: return [.input]
      case .secondary: return paired ? [.secondary] : [.input]
      case .output: return [.output]
      case .comparison: return paired ? [.input, .secondary] : [.input, .output]
      }
    }
    if mode == .split { return paired ? (focusedPane == .output ? [.output] : [.input, .secondary]) : [.input, .output] }
    return [focusedPane]
  }
  private var initialSplitFraction: CGFloat {
    switch form.control {
    case .color: 0.44
    case .date, .timestamp, .file, .image, .field, .pairs, .template: 0.46
    default: session.metadata.id == "cron" ? 0.46 : 0.5
    }
  }
  private var paneSymbols: [WorkspacePane: String] {
    var result: [WorkspacePane: String] = [
      .input: form.isImage ? "photo" : session.inputStyle == .file ? "doc" : form.isForm ? "slider.horizontal.3" : "square.and.pencil",
      .secondary: "doc.on.doc",
      .output: form.isImage ? "photo.on.rectangle" : "doc.text",
    ]
    if session.metadata.id == "color" || session.metadata.id == "contrast" {
      result[.input] = "paintpalette"
    } else if ["timestamp", "date-time", "cron"].contains(session.metadata.id) {
      result[.input] = "clock"
    }
    return result
  }
  private var itemCount: Int? {
    guard session.error == nil, let output = session.output, !output.rows.isEmpty else { return nil }
    return output.rows.count
  }
  private var hasDedicatedBar: Bool {
    [
      "json", "jwt", "hash", "hmac", "regex", "text-replace",
      "text-case", "text-lines", "text-diff", "base64", "url-codec",
      "code-format", "code-minify", "curl-convert", "cookie",
    ].contains(session.metadata.id)
  }
  private var showsGenericParameterBar: Bool {
    !hasDedicatedBar
      && !(session.metadata.id == "qr-code" && session.operation != "scan")
      && session.usesWorkspaceParameters
      && !session.workspaceParameterPlan.fieldIDs.isEmpty
  }
  @ViewBuilder private var dedicatedWorkbenchBar: some View {
    switch session.metadata.id {
    case "json": JsonModeStrip(session: session)
    case "jwt": JwtWorkbenchBar(session: session)
    case "hash", "hmac": CryptoWorkbenchBar(session: session)
    case "regex": RegexCommandBar(session: session)
    case "text-replace": FindReplaceBar(session: session)
    case "text-case": TextCaseStyleBar(session: session)
    case "text-lines": TextLinesBar(session: session)
    case "text-diff": TextDiffToolbar(session: session)
    case "base64", "url-codec": CodecCommandBar(session: session)
    case "code-format", "code-minify": CodeLanguageBar(session: session)
    case "curl-convert", "cookie": CurlAndCookieBar(session: session)
    default: EmptyView()
    }
  }
  var body: some View {
    GeometryReader { bounds in
      Group {
        if detachedPane == nil && session.metadata.id == "json" {
          JsonStudioWorkspaceView(
            session: session,
            resultStatus: resultStatus,
            resultUsesEditor: resultUsesEditor,
            editingBegan: { focusedPane = .input },
            inputEditorState: viewState.inputEditor,
            secondaryEditorState: viewState.secondaryEditor,
            fontSize: fontSize,
            focusedPane: $viewState.focusedPane,
            display: $viewState.display
          ) {
            if let output = session.output { resultActions(output) }
            else { Button {} label: { Label(L10n.tr("Copy"), systemImage: "doc.on.doc") }.disabled(true) }
          } outputBody: {
            if let output = session.output { resultBody(output) }
          }
        } else {
          VStack(spacing: WorkspaceMetrics.paneGap) {
            if detachedPane != nil {
              HStack(spacing: 12) {
                ToolPrimaryControl(session: session, inToolbar: false)
                Spacer()
                workspaceTools
                Button(session.bridge.running ? L10n.tr("Cancel") : form.action) { session.run() }.buttonStyle(.borderedProminent)
              }
              .padding(.horizontal, 14).padding(.vertical, 8)
              .flushWorkbenchRibbon()
            } else if form.control != .generator && session.metadata.id != "http-client" {
              if hasDedicatedBar {
                dedicatedWorkbenchBar
              } else if showsGenericParameterBar {
                WorkspaceParameterBar(session: session, availableWidth: max(0, bounds.size.width - WorkspaceMetrics.inset * 2))
              }
            }

            if detachedPane == nil && form.control == .generator {
              GeneratorWorkspaceView(
                session: session,
                resultStatus: resultStatus,
                resultUsesEditor: resultUsesEditor,
                itemCount: itemCount,
                outputCharacterCount: session.output?.text.count ?? 0
              ) {
                if let output = session.output { resultActions(output) }
                else { Button {} label: { Label(L10n.tr("Copy"), systemImage: "doc.on.doc") }.disabled(true) }
              } outputBody: {
                if let output = session.output { resultBody(output) }
              }
              .frame(maxWidth: .infinity, maxHeight: .infinity)
              .layoutPriority(1)
            } else if detachedPane == nil && session.metadata.id == "http-client" {
              HttpClientWorkspaceView(
                session: session,
                resultStatus: resultStatus,
                resultUsesEditor: resultUsesEditor,
                outputCharacterCount: session.output?.text.count ?? 0,
                editingBegan: { focusedPane = .input },
                editorState: viewState.secondaryEditor
              ) {
                if let output = session.output { resultActions(output) }
                else { Button {} label: { Label(L10n.tr("Copy"), systemImage: "doc.on.doc") }.disabled(true) }
              } outputBody: {
                if let output = session.output { resultBody(output) }
              }
              .frame(maxWidth: .infinity, maxHeight: .infinity)
              .layoutPriority(1)
            } else {
              WorkspacePaneDeck(
                roles: roles, visible: visible,
                titles: [.input: form.inputTitle, .secondary: form.secondaryTitle, .output: form.outputTitle],
                symbols: paneSymbols, formats: formats, initialFraction: initialSplitFraction,
                actions: paneActions
              ) { role in
                switch role {
                case .input: ScenarioInput(session: session, editingBegan: { focusedPane = .input }, editorState: viewState.inputEditor)
                case .secondary: secondaryInput
                case .output: resultPane
                }
              }.frame(maxWidth: .infinity, maxHeight: .infinity).layoutPriority(1)
            }
          }
        }
      }
        .padding(WorkspaceMetrics.inset)
        .animation(WorkspaceMotion.layout(reduceMotion: reduceMotion), value: session.workspaceParameterPlan.fieldIDs)
        .onChange(of: bounds.size.width, initial: true) { _, width in
          let next = max(0, width - WorkspaceMetrics.inset * 2)
          if availableWidth != next { availableWidth = next }
          if detachedPane == nil && session.bridge.workspaceWidth != next { session.bridge.workspaceWidth = next }
        }
    }.background(Color(nsColor: .workspaceBase))
      .overlay(alignment: .bottom) {
        if copyToastVisible {
          StudioCopyToast(message: L10n.tr("Copied to Clipboard"))
            .padding(.bottom, 18)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .allowsHitTesting(false)
        }
      }
      .onChange(of: session.copied) { _, copied in
        if copied { showCopyToast() }
      }
      .onDisappear { copyToastTask?.cancel() }
      .toolbar {
        // In the main window, view switching joins the window toolbar instead of
        // stacking a second control row above the editors.
        if workspaceActive && detachedPane == nil {
          // Separate items in declaration order: view controls, then the favourite,
          // then the primary action as its own prominent glass item at the far end.
          if form.control != .generator && !["http-client", "json"].contains(session.metadata.id) {
            ToolbarItem(placement: .primaryAction) { paneSwitch }
          }
          ToolbarItem(placement: .primaryAction) { windowMenu }
          ToolbarSpacer(.fixed, placement: .primaryAction)
          ToolbarItem(placement: .primaryAction) { favoriteButton }
          ToolbarSpacer(.fixed, placement: .primaryAction)
          ToolbarItem(placement: .primaryAction) {
            Button { session.run() } label: {
              // Tool actions use the same title as the selected operation, including detached windows.
              Label {
                Text(verbatim: session.bridge.running ? L10n.tr("Cancel") : form.action)
              } icon: {
                Image(systemName: session.bridge.running ? "stop.fill" : "play.fill")
              }.labelStyle(.titleAndIcon).padding(.horizontal, 6)
            }.buttonStyle(.borderedProminent)
              .help(session.bridge.running ? L10n.tr("Cancel") : "\(form.action) ⌘↩︎")
          }
        }
      }
      .onAppear { synchronizeResultPresentation() }
      .onChange(of: session.operation) { _, _ in focusedPane = .input }
      .onChange(of: session.bridge.paneRequest) { _, _ in
        guard detachedPane == nil else { return }
        session.chooseLayout(.focused)
        focusedPane = session.bridge.paneIndex == 1 ? .output : .input
      }
      .onChange(of: session.completedRun) { _, _ in
        synchronizeResultPresentation()
      }
  }
  private func synchronizeResultPresentation() {
    guard viewState.completedRun != session.completedRun else { return }
    viewState.completedRun = session.completedRun
    display = session.recommendedDisplay
    selectedArtifact = 0
    viewState.outputEditor.page = EditorPage()
    viewState.outputEditor.pageRevision += 1
    if session.output != nil && detachedPane == nil && (paired || mode == .focused) { focusedPane = .output }
  }
  /// Shown inside detached windows, which have no shared window toolbar.
  private var workspaceTools: some View {
    windowMenu
      .labelStyle(.iconOnly)
      .menuStyle(.button)
      .buttonStyle(.bordered)
      .controlSize(.small)
      .fixedSize()
  }
  private var favoriteButton: some View {
    let favorite = FavoriteTools.ids(favorites).contains(session.metadata.id)
    return Button { favorites = FavoriteTools.toggling(session.metadata.id, in: favorites) } label: {
      Label(L10n.tr("Favorites"), systemImage: favorite ? "star.fill" : "star").contentTransition(.symbolEffect(.replace))
    }.help(favorite ? L10n.tr("Remove from Favorites") : L10n.tr("Add Current Tool to Favorites"))
  }
  private var paneSwitch: some View {
    WorkspaceSegments(items: paneChoices, selection: Binding(get: {
      mode == .split && (!paired || focusedPane != .output) ? "comparison" : focusedPane.rawValue
    }, set: { value in
      if value == "comparison" { session.chooseLayout(.split); focusedPane = .input }
      else { session.chooseLayout(.focused); focusedPane = WorkspacePane(rawValue: value) ?? .input }
    }), symbols: ["input": session.inputStyle == .generator ? "slider.horizontal.3" : "square.and.pencil",
      "secondary": "doc.on.doc", "output": "doc.text", "comparison": "rectangle.split.2x1"],
      inToolbar: true, iconOnly: true)
  }
  private var windowMenu: some View {
    Menu {
      Button(L10n.tr("Open Input in New Window")) { detach(.input) }
      if paired { Button(L10n.tr("Open Second Input in New Window")) { detach(.secondary) } }
      Button(L10n.tr("Open Result in New Window")) { detach(.output) }
      Button(L10n.tr("Open Comparison Window")) { detach(.comparison) }
      Divider()
      Button(L10n.tr("Fit Layout Automatically")) { session.chooseLayout(.automatic) }
    } label: { Label(L10n.tr("Windows and Layout"), systemImage: "rectangle.on.rectangle") }
      .help(L10n.tr("Open in a new window or adjust the layout"))
  }
  private var paneChoices: [(String, String)] {
    var items = [(session.inputStyle == .generator ? L10n.tr("Parameters") : L10n.tr("Input"), "input")]
    if paired { items.append((session.operation == "schema" ? "Schema" : L10n.tr("Comparison Content"), "secondary")) }
    items.append((L10n.tr("Result"), "output"))
    if availableWidth >= WorkspaceLayoutPolicy.minimumSplitWidth { items.append((L10n.tr("Comparison"), "comparison")) }
    return items
  }
  @ViewBuilder private func paneActions(_ role: WorkspacePane) -> some View {
    switch role {
    case .input: ScenarioInputActions(session: session)
    case .secondary: secondaryActions
    case .output:
      if let output = session.output { resultActions(output) }
      else { Button {} label: { Label(L10n.tr("Copy"), systemImage: "doc.on.doc") }.disabled(true) }
    }
    if role != .output && !visible.contains(.output), session.error != nil {
      PaneStatusLabel(status: resultStatus).labelStyle(.iconOnly)
    }
  }
  private var secondaryActions: some View {
    Group {
      Button {
        if let text = NSPasteboard.general.string(forType: .string) { session.input.secondary = text; session.refreshLayout() }
      } label: { Label(L10n.tr("Paste"), systemImage: "doc.on.clipboard") }.help(L10n.tr("Paste Text"))
      Button { session.chooseFile(secondary: true) } label: { Label(L10n.tr("Import…"), systemImage: "square.and.arrow.down") }
        .help(L10n.tr("Import from File"))
      ToolPaneDivider()
      Button { session.input.secondary = "" } label: { Label(L10n.tr("Clear \(form.secondaryTitle)"), systemImage: "trash") }
        .labelStyle(.iconOnly).buttonStyle(PaneHeaderButtonStyle(destructive: true)).help(L10n.tr("Clear \(form.secondaryTitle)"))
    }
  }
  private var secondaryInput: some View {
    VStack(spacing: 0) {
      CodeEditor(text: $session.input.secondary, label: form.secondaryTitle, language: inputLanguage, contentSettled: session.refreshLayout,
        editingBegan: { focusedPane = .secondary }, state: viewState.secondaryEditor)
    }.onDrop(of: [.fileURL], isTargeted: nil) { providers in
      guard let provider = providers.first else { return false }
      _ = provider.loadObject(ofClass: URL.self) { url, _ in
        if let url { Task { @MainActor in session.loadFile(url, secondary: true) } }
      }
      return true
    }
  }
  private var resultPane: some View {
    let preview: AnyView? = (session.output == nil && !session.bridge.running) ? livePreviewContent : nil
    return VStack(spacing: 0) {
      if let error = session.error {
        ResultReportView(report: ResultReport("failure", L10n.tr("Could Not Complete Processing"), error))
        WorkspaceEmptyState(title: L10n.tr("Correct the input and run again"), detail: L10n.tr("Your input has been preserved."), symbol: "square.and.pencil", tint: .secondary) { EmptyView() }
      } else if let output = session.output {
        if !session.current { StaleResultBanner() }
        if let report = output.report { ResultReportView(report: report) }
        resultBody(output).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        if let note = output.note {
          Text(note).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.vertical, 8)
            .overlay(alignment: .top) { Divider().opacity(0.45) }
        }

      } else if let preview {
        preview
      } else {
        WorkspaceEmptyState(title: session.bridge.running ? L10n.tr("Processing Input") : L10n.tr("Results Will Appear Here"),
          detail: session.bridge.running ? L10n.tr("Click Cancel at the top to stop processing.") : L10n.tr("When the input is ready, click “\(form.action)” at the top"),
          symbol: session.error != nil ? "exclamationmark.circle" : form.isImage || session.metadata.id == "qr-code" ? "photo" : session.metadata.symbol,
          tint: session.error == nil ? session.metadata.category.tint : .red) {
          EmptyView()
        }
      }
      if !resultUsesEditor {
        PaneFooterBar {
          if preview != nil {
            Label(L10n.tr("Live Preview"), systemImage: "bolt.fill").foregroundStyle(session.metadata.category.tint)
          } else {
            PaneStatusLabel(status: resultStatus)
          }
        } trailing: {
          if session.error == nil, let output = session.output, !output.text.isEmpty {
            if display == "preview", session.imageArtifact != nil,
              output.artifacts.indices.contains(selectedArtifact) {
              Text(ByteCountFormatter.string(fromByteCount: Int64(output.artifacts[selectedArtifact].data.count), countStyle: .file)).monospacedDigit()
            } else { Text(L10n.tr("Characters: \(output.text.count)")).monospacedDigit() }
          }
        }
      }
    }.id(session.completedRun)
  }
  private var resultUsesEditor: Bool {
    if session.error != nil { return false }
    guard let output = session.output else { return false }
    if output.report != nil { return display == "text" && session.metadata.id != "text-diff" }
    if display == "files" && session.binaryArtifact != nil { return false }
    if display == "preview" && (output.html != nil || session.imageArtifact != nil) { return false }
    if display == "rows" && !output.rows.isEmpty { return false }
    if display == "text", ["hash", "hmac"].contains(session.metadata.id), !output.text.isEmpty,
      !output.text.contains("\n"), output.text.count <= 256 {
      return false
    }
    return session.metadata.id != "text-diff"
  }
  private func resultViews(_ output: ToolOutput) -> [(String, String, String)] {
    if output.report != nil && session.imageArtifact == nil {
      var views = [(session.metadata.id == "json" ? L10n.tr("Path List") : L10n.tr("Issue Details"), "rows", "list.bullet")]
      if output.html != nil { views.append((L10n.tr("Highlighted Comparison"), "preview", "rectangle.split.2x1")) }
      views.append((L10n.tr("Text"), "text", "text.alignleft"))
      return views
    }
    var views = [(session.metadata.id == "http-client" ? L10n.tr("Body") : L10n.tr("Text"), "text", "text.alignleft")]
    if session.binaryArtifact != nil { views.append((L10n.tr("File"), "files", "doc")) }
    if !output.rows.isEmpty {
      views.append((session.metadata.id == "http-client" ? L10n.tr("Status and Response Headers") : L10n.tr("Items"), "rows", "list.bullet"))
    }
    if output.html != nil || session.imageArtifact != nil { views.append((session.metadata.id == "json" ? L10n.tr("Collapsible View") : L10n.tr("Preview"), "preview", "eye")) }
    return views
  }
  private func resultActions(_ output: ToolOutput) -> some View {
    let views = resultViews(output)
    return Group {
      if output.report != nil, output.html != nil {
        WorkspaceSegments(items: [(session.metadata.id == "json" ? L10n.tr("Path") : L10n.tr("Details"), "rows"),
          (L10n.tr("Highlights"), "preview"), (L10n.tr("Text"), "text")], selection: $viewState.display)
          .accessibilityElement(children: .contain).accessibilityLabel(L10n.tr("Result View")).help(L10n.tr("Switch between issue paths and highlighted comparison"))
      } else if views.count > 1 {
        Menu {
          Picker(L10n.tr("Result View"), selection: $viewState.display) {
            ForEach(views, id: \.1) { view in Label(view.0, systemImage: view.2).tag(view.1) }
          }
        } label: {
          let current = views.first { $0.1 == display } ?? views[0]
          Label(current.0, systemImage: current.2)
        }.menuStyle(.button).fixedSize().help(L10n.tr("Switch Result View"))
      }
      if session.binaryArtifact == nil || display == "text" {
        Button { session.copyResult() } label: {
          Label(session.copied ? L10n.tr("Copied") : session.imageArtifact != nil ? L10n.tr("Copy Image") : L10n.tr("Copy"),
            systemImage: session.copied ? "checkmark" : "doc.on.doc").contentTransition(.symbolEffect(.replace))
        }.buttonStyle(PaneHeaderButtonStyle(highlighted: session.copied))
          .help(session.imageArtifact != nil ? L10n.tr("Copy Image") : L10n.tr("Copy Full Result ⌘⇧C")).disabled(!session.current)
      }
      if output.artifacts.isEmpty {
        Button { session.save(session.textArtifact) } label: { Label(L10n.tr("Export…"), systemImage: "square.and.arrow.up") }
          .help(L10n.tr("Export to File")).disabled(!session.current)
      } else if output.artifacts.count == 1 {
        Button { session.save(output.artifacts[0]) } label: {
          Label(session.imageArtifact != nil ? L10n.tr("Save Image…") : L10n.tr("Save File…"), systemImage: "square.and.arrow.down")
        }.help(session.imageArtifact != nil ? L10n.tr("Save Image") : L10n.tr("Save File")).disabled(!session.current)
      } else {
        Menu {
          Button(L10n.tr("Export All to Folder…")) { session.saveAllArtifacts() }
          Divider()
          ForEach(output.artifacts.indices, id: \.self) { index in
            Button(output.artifacts[index].name) { session.save(output.artifacts[index]) }
          }
        } label: { Label(L10n.tr("Export File"), systemImage: "square.and.arrow.up") }
          .fixedSize().help(L10n.tr("Choose a file to export")).disabled(!session.current)
      }
    }
  }

  @ViewBuilder private func resultBody(_ output: ToolOutput) -> some View {
    if display == "files", let artifact = session.binaryArtifact {
      VStack(spacing: 16) {
        Image(systemName: "doc.fill").font(.system(size: 46)).foregroundStyle(.secondary)
        Text(artifact.name).font(.headline)
        Text(artifact.mime).font(.caption).foregroundStyle(.secondary)
        Text(ByteCountFormatter.string(fromByteCount: Int64(artifact.data.count), countStyle: .file)).foregroundStyle(.secondary)
        Button { session.save(artifact) } label: { Label(L10n.tr("Save File…"), systemImage: "square.and.arrow.down") }
          .buttonStyle(.borderedProminent).controlSize(.large).disabled(!session.current)
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    } else if display == "preview", let html = output.html {
      if session.metadata.id == "svg" {
        SvgPreviewContainer(html: html, toolID: session.metadata.id)
      } else {
        SafePreview(html: html, toolID: session.metadata.id)
      }
    } else if display == "preview", session.imageArtifact != nil {
      MediaResultPreview(session: session, output: output, selectedArtifact: $viewState.selectedArtifact)
    } else if display == "rows", output.rows.isEmpty, output.report != nil {
      if let html = output.html { SafePreview(html: html, toolID: session.metadata.id) }
      else {
        CodeEditor(text: .constant(output.text), editable: false, label: L10n.tr("Validation Details"), language: outputLanguage, status: resultStatus, state: viewState.outputEditor, contentID: session.completedRun)
      }
    } else if display == "rows", !output.rows.isEmpty {
      switch session.metadata.id {
      case "text-stats":
        TextStatsDashboardView(rows: output.rows, sourceText: session.input.text, isCurrent: session.current) {
          session.statusMessage = "Copied"
        }
      case "jwt":
        JwtDecodedResultView(rows: output.rows, fontSize: fontSize, isCurrent: session.current) {
          session.statusMessage = "Copied"
        }
      case "pem-certificate":
        CertificateResultView(rows: output.rows, fontSize: fontSize, isCurrent: session.current) {
          session.statusMessage = "Copied"
        }
      case "http-status":
        HttpStatusResultView(rows: output.rows, fontSize: fontSize, isCurrent: session.current) {
          session.statusMessage = "Copied"
        }
      default:
        ResultKeyValueTable(rows: output.rows, report: output.report, toolID: session.metadata.id, fontSize: fontSize, isCurrent: session.current) {
          showCopyToast()
        }
      }
    } else if session.metadata.id == "text-diff" {
      TextDiffResultView(text: output.text, fontSize: fontSize)
    } else if display == "text", ["hash", "hmac"].contains(session.metadata.id), !output.text.isEmpty,
      !output.text.contains("\n"), output.text.count <= 256 {
      DigestResultCardView(
        text: output.text,
        algorithm: session.optionValues["algorithm"] ?? "",
        isCurrent: session.current,
        onCopy: {
          session.copyResult()
          showCopyToast()
        }
      )
    } else {
      CodeEditor(text: .constant(output.text), editable: false, label: form.outputTitle,
        language: outputLanguage, status: resultStatus, state: viewState.outputEditor, contentID: session.completedRun)
    }
  }
  private func showCopyToast() {
    session.statusMessage = "Copied"
    copyToastTask?.cancel()
    withAnimation(StudioMotion.snappy(reduceMotion)) {
      copyToastVisible = true
    }
    copyToastTask = Task {
      try? await Task.sleep(for: .seconds(1.3))
      guard !Task.isCancelled else { return }
      withAnimation(StudioMotion.gentle(reduceMotion)) {
        copyToastVisible = false
      }
    }
  }
  private var livePreviewContent: AnyView? {
    let text = session.input.text
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if session.metadata.id == "text-case" && !text.isEmpty {
      return AnyView(
        LiveTextCaseGalleryView(
          text: text,
          activeMode: session.optionValues["mode"] ?? "camelCase",
          onSelectMode: { mode in
            if let field = T.fields.first(where: { $0.id == "mode" }) {
              field.write(&session.options, mode)
            }
          },
          onCopied: showCopyToast
        )
      )
    } else if session.metadata.id == "text-stats" && !text.isEmpty {
      return AnyView(
        TextStatsDashboardView(
          rows: liveTextStatsRows(for: text),
          sourceText: text,
          isCurrent: true,
          onCopied: showCopyToast
        )
      )
    } else if session.metadata.id == "jwt" && !text.isEmpty {
      let parts = trimmed.split(separator: ".", omittingEmptySubsequences: false)
      if parts.count == 3,
        let _ = try? Base64Codec.decode(String(parts[0]), urlSafe: true),
        let _ = try? Base64Codec.decode(String(parts[1]), urlSafe: true) {
        return AnyView(JwtLiveInspectorView(token: text, fontSize: fontSize, onCopied: showCopyToast))
      }
      return nil
    } else if session.metadata.id == "number-base",
      let radix = Int(session.optionValues["from"] ?? "10"),
      let _ = Int64(trimmed, radix: radix) {
      return AnyView(NumberBaseLiveCardsView(text: text, fromBase: radix, onCopied: showCopyToast))
    } else if session.metadata.id == "color",
      let _ = try? ColorValue.parse(text) {
      return AnyView(ColorLiveFormatsView(text: text, onCopied: showCopyToast))
    } else if ["base64", "url-codec"].contains(session.metadata.id), !text.isEmpty {
      return AnyView(
        CodecLivePreviewView(
          toolID: session.metadata.id,
          inputText: text,
          optionValues: session.optionValues,
          fontSize: fontSize,
          onCopied: showCopyToast
        )
      )
    } else if session.metadata.id == "hash", !text.isEmpty {
      return AnyView(
        HashLiveMultiDigestView(
          inputText: text,
          selectedAlgorithm: session.optionValues["algorithm"] ?? "SHA-256",
          uppercase: session.optionValues["uppercase"] == "true",
          onCopied: showCopyToast
        )
      )
    } else if session.metadata.id == "regex", !text.isEmpty, !(session.optionValues["pattern"] ?? "").isEmpty {
      return AnyView(
        RegexLivePreviewView(
          text: text,
          pattern: session.optionValues["pattern"] ?? "",
          flags: session.optionValues["flags"] ?? "g",
          operation: session.operation,
          replacement: session.optionValues["replacement"] ?? "",
          fontSize: fontSize,
          onCopied: showCopyToast
        )
      )
    } else if session.metadata.id == "text-replace", !text.isEmpty, !(session.optionValues["search"] ?? "").isEmpty {
      return AnyView(
        FindReplaceLivePreviewView(
          text: text,
          search: session.optionValues["search"] ?? "",
          replacement: session.optionValues["replacement"] ?? "",
          isRegex: session.optionValues["regex"] == "true",
          flags: session.optionValues["flags"] ?? "g",
          fontSize: fontSize,
          onCopied: showCopyToast
        )
      )
    } else if session.metadata.id == "contrast",
      let fg = try? ColorValue.parse(text),
      let bgHex = session.optionValues["background"],
      let bg = try? ColorValue.parse(bgHex),
      fg.a == 1, bg.a == 1 {
      return AnyView(ContrastLiveMatrixView(foregroundHex: text, backgroundHex: bgHex, onCopied: showCopyToast))
    } else if session.metadata.id == "timestamp", !trimmed.isEmpty,
      let tz = TimeZone(identifier: session.optionValues["timezone"] ?? TimeZone.current.identifier),
      (Double(trimmed)?.isFinite == true || Dates.parse(trimmed, timeZone: tz) != nil) {
      return AnyView(
        TimestampLiveResultView(
          inputText: text,
          unit: session.optionValues["unit"] ?? "seconds",
          timezoneID: tz.identifier,
          onCopied: showCopyToast
        )
      )
    } else if session.metadata.id == "url-parser", !trimmed.isEmpty, URLComponents(string: trimmed) != nil {
      return AnyView(UrlLiveResultView(urlString: text, onCopied: showCopyToast))
    } else if session.metadata.id == "unit-convert",
      trimmed.range(of: "^[+-]?[0-9]+(?:\\.[0-9]+)?$", options: .regularExpression) != nil,
      let fromUnit = session.optionValues["from"],
      !fromUnit.isEmpty {
      return AnyView(
        UnitConvertLiveCardsView(
          inputText: text,
          fromUnit: fromUnit,
          toUnit: session.optionValues["to"] ?? "B",
          onCopied: showCopyToast
        )
      )
    } else if session.metadata.id == "css-unit",
      let d = Double(trimmed), d.isFinite {
      return AnyView(
        CssUnitLiveCardsView(
          inputText: text,
          fromUnit: session.optionValues["from"] ?? "px",
          toUnit: session.optionValues["to"] ?? "rem",
          optionValues: session.optionValues,
          onCopied: showCopyToast
        )
      )
    } else if session.metadata.id == "number-format",
      trimmed.range(of: "^[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)$", options: .regularExpression) != nil {
      return AnyView(NumberFormatLiveCardView(inputText: text, optionValues: session.optionValues, onCopied: showCopyToast))
    } else {
      return nil
    }
  }
  private func liveTextStatsRows(for text: String) -> [ResultRow] {
    var lineCount = text.isEmpty ? 0 : 1
    var previous: UInt32 = 0
    for scalar in text.unicodeScalars {
      switch scalar.value {
      case 10: if previous != 13 { lineCount += 1 }
      case 13, 0x85, 0x2028, 0x2029: lineCount += 1
      default: break
      }
      previous = scalar.value
    }
    return [
      ResultRow(L10n.tr("Graphemes"), String(text.count)),
      ResultRow(L10n.tr("Unicode Code Points"), String(text.unicodeScalars.count)),
      ResultRow(L10n.tr("UTF-16 Units"), String(text.utf16.count)),
      ResultRow(L10n.tr("UTF-8 Bytes"), String(text.utf8.count)),
      ResultRow(L10n.tr("Lines"), String(lineCount)),
      ResultRow(L10n.tr("Words (Whitespace-Separated)"), String(text.split(whereSeparator: { $0.isWhitespace }).count)),
    ]
  }
  private func detach(_ pane: DetachedWorkspacePane) { DetachedWorkspaceWindows.shared.open(session, pane: pane) }
}
