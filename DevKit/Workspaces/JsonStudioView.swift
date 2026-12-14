import DevKitCore
import SwiftUI

// MARK: - Native JSON Tree Model

enum JsonNodeValue: Equatable, Sendable {
  case object([(key: String, value: JsonTreeNode)])
  case array([JsonTreeNode])
  case string(String)
  case number(String)
  case bool(Bool)
  case null

  static func == (lhs: JsonNodeValue, rhs: JsonNodeValue) -> Bool {
    switch (lhs, rhs) {
    case (.null, .null): true
    case (.bool(let a), .bool(let b)): a == b
    case (.number(let a), .number(let b)): a == b
    case (.string(let a), .string(let b)): a == b
    case (.array(let a), .array(let b)): a == b
    case (.object(let a), .object(let b)):
      a.count == b.count && zip(a, b).allSatisfy { $0.0.key == $0.1.key && $0.0.value == $0.1.value }
    default: false
    }
  }
}

struct JsonTreeNode: Identifiable, Equatable, Sendable {
  let id: String
  let pointer: String
  let keyLabel: String?
  let depth: Int
  let value: JsonNodeValue

  var isContainer: Bool {
    switch value {
    case .object, .array: true
    default: false
    }
  }

  var childNodes: [JsonTreeNode] {
    switch value {
    case .object(let entries): entries.map(\.value)
    case .array(let items): items
    default: []
    }
  }

  var typeTag: String {
    switch value {
    case .object(let entries): "{ \(entries.count) }"
    case .array(let items): "[ \(items.count) ]"
    case .string: "str"
    case .number: "num"
    case .bool: "bool"
    case .null: "null"
    }
  }

  var previewText: String {
    switch value {
    case .object(let entries): "{\(entries.count)}"
    case .array(let items): "[\(items.count)]"
    case .string(let s): "\"\(s)\""
    case .number(let n): n
    case .bool(let b): b ? "true" : "false"
    case .null: "null"
    }
  }

  var copyableValueText: String {
    switch value {
    case .string(let s): s
    case .number(let n): n
    case .bool(let b): b ? "true" : "false"
    case .null: "null"
    case .object, .array: jsonSnippet(pretty: true)
    }
  }

  func jsonSnippet(pretty: Bool = true) -> String {
    func toFoundation(_ node: JsonTreeNode) -> Any {
      switch node.value {
      case .object(let entries):
        var dict: [String: Any] = [:]
        for entry in entries { dict[entry.key] = toFoundation(entry.value) }
        return dict
      case .array(let items):
        return items.map(toFoundation)
      case .string(let s): return s
      case .number(let n): return (Decimal(string: n, locale: Locale(identifier: "en_US_POSIX")) as NSDecimalNumber?) ?? NSNumber(value: Double(n) ?? 0)
      case .bool(let b): return b
      case .null: return NSNull()
      }
    }
    let obj = toFoundation(self)
    guard JSONSerialization.isValidJSONObject(obj),
      let data = try? JSONSerialization.data(withJSONObject: obj, options: pretty ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]),
      let str = String(data: data, encoding: .utf8)
    else { return previewText }
    return str
  }
}

struct JsonParsedSummary: Sendable {
  let root: JsonTreeNode?
  let objects: Int
  let arrays: Int
  let leaves: Int
  let maxDepth: Int
  let truncated: Bool
  let errorMessage: String?
  let isEmpty: Bool

  static let empty = JsonParsedSummary(
    root: nil, objects: 0, arrays: 0, leaves: 0, maxDepth: 0,
    truncated: false, errorMessage: nil, isEmpty: true
  )

  static func parse(_ text: String) -> JsonParsedSummary {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return .empty }
    guard text.utf8.count <= 262_144 else {
      return JsonParsedSummary(
        root: nil, objects: 0, arrays: 0, leaves: 0, maxDepth: 0,
        truncated: true, errorMessage: nil, isEmpty: false
      )
    }
    do {
      let obj = try JSONSerialization.jsonObject(with: Data(trimmed.utf8), options: [.fragmentsAllowed])
      var objects = 0, arrays = 0, leaves = 0, maxDepth = 0, totalNodes = 0
      var hitLimit = false

      func escapeKey(_ k: String) -> String {
        if k.range(of: "^[A-Za-z_][A-Za-z0-9_]*$", options: .regularExpression) != nil {
          return ".\(k)"
        }
        let escaped = k.replacingOccurrences(of: "'", with: "\\'")
        return "['\(escaped)']"
      }

      func escapePointer(_ k: String) -> String {
        "/" + k.replacingOccurrences(of: "~", with: "~0").replacingOccurrences(of: "/", with: "~1")
      }

      func build(_ value: Any, path: String, pointer: String, keyLabel: String?, depth: Int) -> JsonTreeNode {
        totalNodes += 1
        maxDepth = max(maxDepth, depth)
        if totalNodes > 3000 { hitLimit = true }

        if let dict = value as? [String: Any] {
          objects += 1
          if hitLimit {
            return JsonTreeNode(id: path, pointer: pointer, keyLabel: keyLabel, depth: depth, value: .object([]))
          }
          let sortedKeys = dict.keys.sorted()
          var entries: [(String, JsonTreeNode)] = []
          entries.reserveCapacity(sortedKeys.count)
          for k in sortedKeys {
            if totalNodes > 3000 { hitLimit = true; break }
            let child = build(
              dict[k]!,
              path: path + escapeKey(k),
              pointer: pointer + escapePointer(k),
              keyLabel: k,
              depth: depth + 1
            )
            entries.append((k, child))
          }
          return JsonTreeNode(id: path, pointer: pointer, keyLabel: keyLabel, depth: depth, value: .object(entries))
        }

        if let arr = value as? [Any] {
          arrays += 1
          if hitLimit {
            return JsonTreeNode(id: path, pointer: pointer, keyLabel: keyLabel, depth: depth, value: .array([]))
          }
          var items: [JsonTreeNode] = []
          items.reserveCapacity(arr.count)
          for (idx, item) in arr.enumerated() {
            if totalNodes > 3000 { hitLimit = true; break }
            let child = build(
              item,
              path: "\(path)[\(idx)]",
              pointer: "\(pointer)/\(idx)",
              keyLabel: "[\(idx)]",
              depth: depth + 1
            )
            items.append(child)
          }
          return JsonTreeNode(id: path, pointer: pointer, keyLabel: keyLabel, depth: depth, value: .array(items))
        }

        leaves += 1
        if value is NSNull {
          return JsonTreeNode(id: path, pointer: pointer, keyLabel: keyLabel, depth: depth, value: .null)
        }
        if let number = value as? NSNumber {
          if CFGetTypeID(number) == CFBooleanGetTypeID() {
            return JsonTreeNode(id: path, pointer: pointer, keyLabel: keyLabel, depth: depth, value: .bool(number.boolValue))
          }
          return JsonTreeNode(id: path, pointer: pointer, keyLabel: keyLabel, depth: depth, value: .number(number.stringValue))
        }
        return JsonTreeNode(id: path, pointer: pointer, keyLabel: keyLabel, depth: depth, value: .string(String(describing: value)))
      }

      let root = build(obj, path: "$", pointer: "", keyLabel: nil, depth: 0)
      return JsonParsedSummary(
        root: root, objects: objects, arrays: arrays, leaves: leaves,
        maxDepth: maxDepth, truncated: hitLimit, errorMessage: nil, isEmpty: false
      )
    } catch {
      return JsonParsedSummary(
        root: nil, objects: 0, arrays: 0, leaves: 0, maxDepth: 0,
        truncated: false, errorMessage: error.localizedDescription, isEmpty: false
      )
    }
  }
}

// MARK: - Interactive JSON Studio Workspace

struct JsonStudioWorkspaceView<T: ToolModule, OutputActions: View, OutputBody: View>: View {
  @Bindable var session: ToolSession<T>
  let resultStatus: PaneStatus
  let resultUsesEditor: Bool
  let editingBegan: () -> Void
  let inputEditorState: EditorViewState
  let secondaryEditorState: EditorViewState
  let fontSize: CGFloat
  @Binding var focusedPane: WorkspacePane
  @Binding var display: String
  @ViewBuilder let outputActions: () -> OutputActions
  @ViewBuilder let outputBody: () -> OutputBody

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var explorerTab = "tree"
  @State private var treeQuery = ""
  @State private var expandedPaths: Set<String> = ["$"]
  @State private var selectedNodeID: String? = "$"
  @State private var copiedBreadcrumb = false
  @State private var cachedSummary = JsonParsedSummary.empty
  @State private var cachedFlatNodes: [JsonTreeNode] = []

  private var opField: OptionField<T.Options>? { T.fields.first { $0.id == "operation" } }
  private var syntaxField: OptionField<T.Options>? { T.fields.first { $0.id == "syntax" } }
  private var pathField: OptionField<T.Options>? { T.fields.first { $0.id == "path" } }
  private var nameField: OptionField<T.Options>? { T.fields.first { $0.id == "name" } }

  private var operationBinding: Binding<String> {
    Binding(
      get: { opField?.read(session.options) ?? "format" },
      set: { opField?.write(&session.options, $0) }
    )
  }

  private var isPaired: Bool {
    ["diff", "schema"].contains(session.operation)
  }

  private var sourceTextToExplore: String {
    if session.current, let out = session.output, !out.text.isEmpty,
      ["format", "query"].contains(session.operation) {
      return out.text
    }
    return session.input.text
  }

  private func rebuildSummaryAndTree() {
    let summary = JsonParsedSummary.parse(sourceTextToExplore)
    cachedSummary = summary
    if let root = summary.root {
      cachedFlatNodes = flattenedVisibleNodes(from: root)
    } else {
      cachedFlatNodes = []
    }
  }

  private func rebuildFlatTreeOnly() {
    if let root = cachedSummary.root {
      cachedFlatNodes = flattenedVisibleNodes(from: root)
    } else {
      cachedFlatNodes = []
    }
  }

  var body: some View {
    let summary = cachedSummary
    VStack(spacing: WorkspaceMetrics.paneGap) {
      studioHeader(summary: summary)

      if isPaired {
        WorkspacePaneDeck(
          roles: [.input, .secondary, .output],
          visible: focusedPane == .output ? [.output] : [.input, .secondary],
          titles: [
            .input: session.presentation.inputTitle,
            .secondary: session.presentation.secondaryTitle,
            .output: session.presentation.outputTitle,
          ],
          symbols: [.input: "curlybraces", .secondary: "doc.on.doc", .output: "doc.text"],
          formats: [.input: "JSON", .secondary: "JSON"],
          initialFraction: 0.5
        ) { role in
          if role == .input {
            ScenarioInputActions(session: session)
          } else if role == .secondary {
            secondaryActions
          } else {
            outputActions()
          }
        } pane: { role in
          switch role {
          case .input:
            ScenarioInput(session: session, editingBegan: { focusedPane = .input }, editorState: inputEditorState)
          case .secondary:
            CodeEditor(
              text: $session.input.secondary,
              label: session.presentation.secondaryTitle,
              language: .json,
              contentSettled: session.refreshLayout,
              editingBegan: { focusedPane = .secondary },
              state: secondaryEditorState
            )
          case .output:
            standardOutputPane
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .layoutPriority(1)
      } else {
        WorkspacePaneDeck(
          roles: [.input, .output],
          visible: [.input, .output],
          titles: [
            .input: session.presentation.inputTitle,
            .output: session.presentation.outputTitle,
          ],
          symbols: [.input: "curlybraces", .output: "square.grid.3x1.folder.badge.plus"],
          formats: [.input: "JSON"],
          initialFraction: 0.45
        ) { role in
          if role == .input {
            ScenarioInputActions(session: session)
          } else {
            explorerHeaderActions
          }
        } pane: { role in
          if role == .input {
            ScenarioInput(session: session, editingBegan: { focusedPane = .input }, editorState: inputEditorState)
          } else {
            interactiveExplorerPane(summary: summary)
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .layoutPriority(1)
      }
    }
    .onChange(of: sourceTextToExplore, initial: true) { _, _ in
      rebuildSummaryAndTree()
    }
    .onChange(of: expandedPaths) { _, _ in
      rebuildFlatTreeOnly()
    }
    .onChange(of: treeQuery) { _, _ in
      rebuildFlatTreeOnly()
    }
    .onChange(of: session.operation) { _, next in
      if ["minify", "typescript"].contains(next) {
        explorerTab = "code"
      } else if ["validate", "tree"].contains(next) {
        explorerTab = "tree"
      }
    }
    .onChange(of: session.completedRun) { _, _ in
      if ["minify", "typescript"].contains(session.operation) {
        explorerTab = "code"
      } else if session.error == nil && session.output?.report != nil {
        explorerTab = "code"
      }
    }
  }

  // MARK: - Studio Header

  private func studioHeader(summary: JsonParsedSummary) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 10) {
        if let opField, case .choice(let choices) = opField.kind {
          SlidingPillBar(
            options: choices.map { mode in
              SlidingPillOption(
                id: mode,
                title: ToolOptionLabels.title(mode),
                symbol: ToolOptionLabels.symbol(mode),
                tint: .indigo
              )
            },
            selection: operationBinding,
            scrollable: true,
            compact: true
          )
        }

        if isPaired {
          let paneChoice = Binding<String>(
            get: { focusedPane == .output ? "output" : "inputs" },
            set: { next in
              withAnimation(StudioMotion.snappy(reduceMotion)) {
                focusedPane = next == "output" ? .output : .input
              }
            }
          )
          SlidingPillBar(
            options: [
              SlidingPillOption(id: "inputs", title: L10n.tr("Inputs"), symbol: "rectangle.split.2x1", tint: .indigo),
              SlidingPillOption(id: "output", title: L10n.tr("Result"), symbol: "doc.text", tint: .indigo),
            ],
            selection: paneChoice,
            compact: true
          )
        }

        Spacer(minLength: 4)

        if !summary.isEmpty {
          HStack(spacing: 6) {
            if summary.errorMessage != nil {
              statusBadge(L10n.tr("Syntax Error"), symbol: "xmark.circle.fill", tint: .red)
            } else {
              statusBadge(L10n.tr("Valid JSON"), symbol: "checkmark.circle.fill", tint: .green)
              if !summary.truncated {
                metricChip(L10n.tr("Object"), value: summary.objects)
                metricChip(L10n.tr("Array"), value: summary.arrays)
                metricChip(L10n.tr("Nesting Depth"), value: summary.maxDepth)
              }
            }
          }
        }
      }

      if session.operation == "query", let syntaxField, let pathField {
        let syntaxBinding = Binding(get: { syntaxField.read(session.options) }, set: { syntaxField.write(&session.options, $0) })
        let pathBinding = Binding(get: { pathField.read(session.options) }, set: { pathField.write(&session.options, $0) })
        let isPointer = syntaxBinding.wrappedValue == "pointer"
        let presets = isPointer ? ["", "/users/0/name", "/version"] : ["$", "$.users[*].name", "$.name"]

        Divider().opacity(0.45)

        HStack(spacing: 10) {
          if case .choice(let syntaxes) = syntaxField.kind {
            SlidingPillBar(
              options: syntaxes.map {
                SlidingPillOption(id: $0, title: ToolOptionLabels.title($0), tint: .indigo)
              },
              selection: syntaxBinding,
              compact: true
            )
          }
          TextField(isPointer ? "/users/0/name" : "$.users[0].name", text: pathBinding)
            .textFieldStyle(.plain)
            .font(.system(size: 12.5, design: .monospaced))
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .onSubmit { session.run() }
            .accessibilityLabel(pathField.label)

          PresetChipBar(items: presets.map { expr in
            PresetChipItem(
              id: "jp-\(expr)",
              title: expr.isEmpty ? L10n.tr("Root") : expr,
              monospaced: !expr.isEmpty,
              active: pathBinding.wrappedValue == expr
            ) { pathBinding.wrappedValue = expr }
          })
        }
      } else if session.operation == "typescript", let nameField {
        let nameBinding = Binding(get: { nameField.read(session.options) }, set: { nameField.write(&session.options, $0) })
        Divider().opacity(0.45)
        HStack(spacing: 10) {
          Text(nameField.label)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(.secondary)
          TextField("Root", text: nameBinding)
            .textFieldStyle(.plain)
            .font(.system(size: 12.5, design: .monospaced))
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .frame(maxWidth: 220)
            .onSubmit { session.run() }
          Spacer()
        }
      }
    }
    .padding(.horizontal, 12).padding(.vertical, 8)
    .flushWorkbenchRibbon()
  }

  private func statusBadge(_ title: String, symbol: String, tint: Color) -> some View {
    Label(title, systemImage: symbol)
      .font(.system(size: 11, weight: .semibold))
      .foregroundStyle(tint)
      .padding(.horizontal, 9).padding(.vertical, 4)
      .background(tint.opacity(0.12), in: Capsule())
      .transition(.opacity.combined(with: .scale(scale: 0.94)))
  }

  private func metricChip(_ label: String, value: Int) -> some View {
    HStack(spacing: 4) {
      Text(label).foregroundStyle(.secondary)
      Text("\(value)")
        .fontWeight(.semibold)
        .monospacedDigit()
        .contentTransition(.numericText())
    }
    .font(.system(size: 11))
    .padding(.horizontal, 8).padding(.vertical, 3.5)
    .background(Color(nsColor: .workspaceSubtleSurface), in: Capsule())
  }

  // MARK: - Explorer Header & Content

  @ViewBuilder private var explorerHeaderActions: some View {
    SlidingPillBar(
      options: [
        SlidingPillOption(id: "tree", title: L10n.tr("Tree"), symbol: "list.bullet.indent", tint: .indigo),
        SlidingPillOption(id: "table", title: L10n.tr("Table"), symbol: "tablecells", tint: .indigo),
        SlidingPillOption(id: "code", title: L10n.tr("Code"), symbol: "curlybraces", tint: .indigo),
      ],
      selection: $explorerTab,
      compact: true
    )

    if explorerTab == "code", let _ = session.output {
      outputActions()
    } else {
      Button {
        let text = session.current ? (session.output?.text ?? "") : sourceTextToExplore
        if Clipboard.copy(text) {
          session.statusMessage = "Copied"
        }
      } label: {
        Label(L10n.tr("Copy"), systemImage: "doc.on.doc")
      }
      .disabled(sourceTextToExplore.isEmpty)
      .help(L10n.tr("Copy Full Result ⌘⇧C"))
    }
  }

  @ViewBuilder private func interactiveExplorerPane(summary: JsonParsedSummary) -> some View {
    if explorerTab == "code" {
      standardOutputPane
    } else if let error = session.error {
      VStack(spacing: 0) {
        ResultReportView(report: ResultReport("failure", L10n.tr("Could Not Complete Processing"), error))
        WorkspaceEmptyState(
          title: L10n.tr("Correct the input and run again"),
          detail: L10n.tr("Your input has been preserved."),
          symbol: "exclamationmark.triangle",
          tint: .red
        ) { EmptyView() }
        PaneFooterBar {
          PaneStatusLabel(status: resultStatus)
        } trailing: { EmptyView() }
      }
    } else if summary.isEmpty && session.output == nil {
      VStack(spacing: 0) {
        WorkspaceEmptyState(
          title: L10n.tr("Interactive JSON Explorer"),
          detail: L10n.tr("Enter JSON on the left or load an example to browse the tree and table live."),
          symbol: "curlybraces",
          tint: .indigo
        ) {
          Button { session.useExample() } label: {
            Label(L10n.tr("Load Example"), systemImage: "lightbulb")
          }
        }
        PaneFooterBar {
          PaneStatusLabel(status: resultStatus)
        } trailing: { EmptyView() }
      }
    } else if let parseError = summary.errorMessage {
      VStack(spacing: 0) {
        ResultReportView(report: ResultReport("failure", L10n.tr("JSON Validation Failed"), parseError))
        WorkspaceEmptyState(
          title: L10n.tr("Fix syntax on the left to unlock Tree & Table views"),
          detail: L10n.tr("Or click Validate / Format in the toolbar for detailed diagnostics."),
          symbol: "wrench.and.screwdriver",
          tint: .orange
        ) { EmptyView() }
        PaneFooterBar {
          PaneStatusLabel(status: resultStatus)
        } trailing: { EmptyView() }
      }
    } else if let root = summary.root {
      VStack(spacing: 0) {
        if !session.current && session.output != nil {
          StaleResultBanner()
        }
        if explorerTab == "tree" {
          jsonTreeExplorer(root: root, truncated: summary.truncated)
        } else {
          jsonTableExplorer(root: root)
        }
        PaneFooterBar {
          if session.current {
            PaneStatusLabel(status: resultStatus)
          } else {
            Label(L10n.tr("Live Preview"), systemImage: "bolt.fill")
              .foregroundStyle(.indigo)
          }
        } trailing: {
          Text(ByteCountFormatter.string(fromByteCount: Int64(sourceTextToExplore.utf8.count), countStyle: .file))
            .monospacedDigit()
        }
      }
    } else {
      standardOutputPane
    }
  }

  private var standardOutputPane: some View {
    VStack(spacing: 0) {
      if let error = session.error {
        ResultReportView(report: ResultReport("failure", L10n.tr("Could Not Complete Processing"), error))
        WorkspaceEmptyState(
          title: L10n.tr("Correct the input and run again"),
          detail: L10n.tr("Your input has been preserved."),
          symbol: "square.and.pencil",
          tint: .secondary
        ) { EmptyView() }
      } else if let output = session.output {
        if !session.current { StaleResultBanner() }
        if let report = output.report { ResultReportView(report: report) }
        outputBody().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      } else {
        WorkspaceEmptyState(
          title: session.bridge.running ? L10n.tr("Processing Input") : L10n.tr("Results Will Appear Here"),
          detail: session.bridge.running
            ? L10n.tr("Click Cancel at the top to stop processing.")
            : L10n.tr("When the input is ready, click “\(session.presentation.action)” at the top"),
          symbol: "curlybraces",
          tint: .indigo
        ) { EmptyView() }
      }
      if !resultUsesEditor {
        PaneFooterBar {
          PaneStatusLabel(status: resultStatus)
        } trailing: {
          if session.error == nil, let output = session.output, !output.text.isEmpty {
            Text(L10n.tr("Characters: \(output.text.count)")).monospacedDigit()
          }
        }
      }
    }
    .id(session.completedRun)
  }

  // MARK: - Interactive Collapsible Tree

  private func flattenedVisibleNodes(from root: JsonTreeNode) -> [JsonTreeNode] {
    let query = treeQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    var result: [JsonTreeNode] = []

    func matches(_ node: JsonTreeNode) -> Bool {
      if query.isEmpty { return true }
      if let key = node.keyLabel, key.localizedCaseInsensitiveContains(query) { return true }
      if node.previewText.localizedCaseInsensitiveContains(query) { return true }
      return node.childNodes.contains(where: matches)
    }

    func walk(_ node: JsonTreeNode) {
      guard matches(node) else { return }
      result.append(node)
      let shouldExpand = !query.isEmpty || expandedPaths.contains(node.id)
      if node.isContainer && shouldExpand {
        for child in node.childNodes { walk(child) }
      }
    }

    walk(root)
    return result
  }

  private func allContainerIDs(from root: JsonTreeNode) -> Set<String> {
    var ids: Set<String> = []
    func walk(_ node: JsonTreeNode) {
      if node.isContainer {
        ids.insert(node.id)
        for child in node.childNodes { walk(child) }
      }
    }
    walk(root)
    return ids
  }

  private func findNode(id: String?, in node: JsonTreeNode) -> JsonTreeNode? {
    guard let id else { return nil }
    if node.id == id { return node }
    for child in node.childNodes {
      if let found = findNode(id: id, in: child) { return found }
    }
    return nil
  }

  private func jsonTreeExplorer(root: JsonTreeNode, truncated: Bool) -> some View {
    let nodes = cachedFlatNodes
    let selected = findNode(id: selectedNodeID, in: root) ?? root

    return VStack(spacing: 0) {
      HStack(spacing: 8) {
        HStack(spacing: 6) {
          Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(.secondary)
          TextField(L10n.tr("Filter keys or values…"), text: $treeQuery)
            .textFieldStyle(.plain)
            .font(.system(size: 12))
          if !treeQuery.isEmpty {
            Button { treeQuery = "" } label: {
              Image(systemName: "xmark.circle.fill").font(.system(size: 11)).foregroundStyle(.tertiary)
            }.buttonStyle(.plain)
          }
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(Color(nsColor: .workspaceCard), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
        }

        Button {
          withAnimation(StudioMotion.snappy(reduceMotion)) {
            expandedPaths = allContainerIDs(from: root)
          }
        } label: {
          Label(L10n.tr("Expand All"), systemImage: "arrow.down.right.and.arrow.up.left")
        }
        .buttonStyle(PaneHeaderButtonStyle())
        .labelStyle(.iconOnly)
        .help(L10n.tr("Expand All"))

        Button {
          withAnimation(StudioMotion.snappy(reduceMotion)) {
            expandedPaths = ["$"]
          }
        } label: {
          Label(L10n.tr("Collapse All"), systemImage: "arrow.up.left.and.arrow.down.right")
        }
        .buttonStyle(PaneHeaderButtonStyle())
        .labelStyle(.iconOnly)
        .help(L10n.tr("Collapse All"))
      }
      .padding(.horizontal, 12).padding(.vertical, 7)
      .background(Color(nsColor: .workspaceSubtleSurface))
      .overlay(alignment: .bottom) { Divider().opacity(0.45) }

      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(nodes) { node in
            JsonTreeRow(
              node: node,
              isExpanded: !treeQuery.isEmpty || expandedPaths.contains(node.id),
              isSelected: selectedNodeID == node.id,
              onToggle: {
                withAnimation(StudioMotion.snappy(reduceMotion)) {
                  if expandedPaths.contains(node.id) { expandedPaths.remove(node.id) }
                  else { expandedPaths.insert(node.id) }
                }
              },
              onSelect: {
                withAnimation(StudioMotion.gentle(reduceMotion)) {
                  selectedNodeID = node.id
                }
              },
              onCopyPath: {
                if Clipboard.copy(node.id) { session.statusMessage = "Copied" }
              },
              onCopyValue: {
                if Clipboard.copy(node.copyableValueText) { session.statusMessage = "Copied" }
              }
            )
          }
          if truncated {
            Text(L10n.tr("Large content is only partially previewed. Copy or export for the full text."))
              .font(.caption)
              .foregroundStyle(.secondary)
              .padding(12)
          }
        }
        .padding(.vertical, 4)
      }

      HStack(spacing: 8) {
        Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
          .font(.system(size: 10.5))
          .foregroundStyle(.indigo)
        Text(selected.id)
          .font(.system(size: 11, design: .monospaced))
          .lineLimit(1)
          .truncationMode(.middle)
          .textSelection(.enabled)
        Spacer()
        if session.operation == "query", let pathField, let syntaxField {
          let isPointer = syntaxField.read(session.options) == "pointer"
          Button(L10n.tr("Use as Query")) {
            pathField.write(&session.options, isPointer ? selected.pointer : selected.id)
          }
          .buttonStyle(PaneHeaderButtonStyle(highlighted: true))
        }
        Button {
          if Clipboard.copy(selected.id) {
            session.statusMessage = "Copied"
            copiedBreadcrumb = true
            Task {
              try? await Task.sleep(for: .seconds(1.2))
              copiedBreadcrumb = false
            }
          }
        } label: {
          Label(copiedBreadcrumb ? L10n.tr("Copied") : L10n.tr("Copy Path"), systemImage: copiedBreadcrumb ? "checkmark" : "doc.on.doc")
            .contentTransition(.symbolEffect(.replace))
            .symbolEffect(.bounce, value: copiedBreadcrumb)
        }
        .buttonStyle(PaneHeaderButtonStyle(highlighted: copiedBreadcrumb))
      }
      .padding(.horizontal, 12).padding(.vertical, 6)
      .background(Color(nsColor: .workspaceSubtleSurface))
      .overlay(alignment: .top) { Divider().opacity(0.45) }
    }
  }

  // MARK: - Interactive Table View

  @ViewBuilder private func jsonTableExplorer(root: JsonTreeNode) -> some View {
    let arrayItems: [JsonTreeNode]? = {
      if case .array(let items) = root.value { return items }
      if case .object(let entries) = root.value, entries.count == 1,
        case .array(let items) = entries[0].value.value {
        return items
      }
      return nil
    }()

    if let arrayItems, !arrayItems.isEmpty,
      arrayItems.allSatisfy({ if case .object = $0.value { return true }; return false }) {
      jsonObjectArrayTable(items: arrayItems)
    } else {
      let flatRows = flattenLeafRows(node: root)
      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(Array(flatRows.enumerated()), id: \.offset) { index, row in
            HStack(alignment: .top, spacing: 12) {
              Text(row.path)
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundStyle(.indigo)
                .frame(minWidth: 130, maxWidth: 200, alignment: .leading)
                .textSelection(.enabled)
              Text(row.typeTag)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Color(nsColor: .workspaceSubtleSurface), in: Capsule())
              Text(row.value)
                .font(.system(size: fontSize - 0.5, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(index.isMultiple(of: 2) ? .clear : .primary.opacity(0.02))
            Divider().opacity(0.4)
          }
        }
      }
    }
  }

  private func jsonObjectArrayTable(items: [JsonTreeNode]) -> some View {
    var columnSet = Set<String>()
    var columns: [String] = []
    for item in items.prefix(100) {
      if case .object(let entries) = item.value {
        for entry in entries where columnSet.insert(entry.key).inserted {
          columns.append(entry.key)
        }
      }
    }

    return VStack(spacing: 0) {
      HStack(spacing: 10) {
        StudioAnimatedBadge(title: L10n.tr("Rows"), value: "\(items.count)", symbol: "tablecells", tint: .indigo)
        StudioAnimatedBadge(title: L10n.tr("Columns"), value: "\(columns.count)", symbol: "rectangle.split.3x1", tint: .teal)
        Spacer()
        Text(L10n.tr("Click any cell to copy value"))
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
      }
      .padding(.horizontal, 12).padding(.vertical, 6)
      .background(Color(nsColor: .workspaceSubtleSurface))
      .overlay(alignment: .bottom) { Divider().opacity(0.45) }

      ScrollView([.vertical, .horizontal]) {
        LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
          Section {
            ForEach(Array(items.prefix(500).enumerated()), id: \.offset) { rowIndex, item in
              HStack(spacing: 0) {
                Text("\(rowIndex + 1)")
                  .font(.system(size: 11, design: .monospaced))
                  .foregroundStyle(.tertiary)
                  .frame(width: 42, alignment: .center)
                ForEach(columns, id: \.self) { col in
                  let cellNode: JsonTreeNode? = {
                    if case .object(let entries) = item.value {
                      return entries.first { $0.key == col }?.value
                    }
                    return nil
                  }()
                  JsonTableCellView(node: cellNode) { copiedText in
                    if Clipboard.copy(copiedText) {
                      session.statusMessage = "Copied"
                    }
                  }
                }
              }
              .background(rowIndex.isMultiple(of: 2) ? .clear : .primary.opacity(0.02))
              Divider().opacity(0.4)
            }
          } header: {
            HStack(spacing: 0) {
              Text("#")
                .frame(width: 42, alignment: .center)
              ForEach(columns, id: \.self) { col in
                Text(col)
                  .lineLimit(1)
                  .frame(width: 150, alignment: .leading)
                  .padding(.horizontal, 10).padding(.vertical, 8)
              }
            }
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(.secondary)
            .background(Color(nsColor: .workspaceRibbon))
            .overlay(alignment: .bottom) { Divider().opacity(0.6) }
          }
        }
      }
    }
  }

  private func flattenLeafRows(node: JsonTreeNode) -> [(path: String, typeTag: String, value: String)] {
    var rows: [(String, String, String)] = []
    func walk(_ n: JsonTreeNode) {
      if n.isContainer {
        let children = n.childNodes
        if children.isEmpty { rows.append((n.id, n.typeTag, n.previewText)) }
        for child in children {
          if rows.count >= 1000 { break }
          walk(child)
        }
      } else {
        rows.append((n.id, n.typeTag, n.previewText))
      }
    }
    walk(node)
    return rows
  }

  private var secondaryActions: some View {
    Group {
      Button {
        if let text = NSPasteboard.general.string(forType: .string) {
          session.input.secondary = text
          session.refreshLayout()
        }
      } label: { Label(L10n.tr("Paste"), systemImage: "doc.on.clipboard") }.help(L10n.tr("Paste Text"))
      Button { session.chooseFile(secondary: true) } label: {
        Label(L10n.tr("Import…"), systemImage: "square.and.arrow.down")
      }.help(L10n.tr("Import from File"))
      ToolPaneDivider()
      Button { session.input.secondary = "" } label: {
        Label(L10n.tr("Clear \(session.presentation.secondaryTitle)"), systemImage: "trash")
      }
      .labelStyle(.iconOnly)
      .buttonStyle(PaneHeaderButtonStyle(destructive: true))
    }
  }
}

private struct JsonTreeRow: View {
  let node: JsonTreeNode
  let isExpanded: Bool
  let isSelected: Bool
  let onToggle: () -> Void
  let onSelect: () -> Void
  let onCopyPath: () -> Void
  let onCopyValue: () -> Void
  @State private var copied = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var typeColor: Color {
    switch node.value {
    case .object: .indigo
    case .array: .teal
    case .string: .orange
    case .number: .green
    case .bool: .purple
    case .null: .secondary
    }
  }

  var body: some View {
    HStack(spacing: 6) {
      if node.depth > 0 {
        HStack(spacing: 15) {
          ForEach(0..<node.depth, id: \.self) { _ in
            Rectangle()
              .fill(Color.primary.opacity(0.08))
              .frame(width: 1, height: 18)
          }
        }
        .padding(.leading, 6)
      }

      if node.isContainer {
        Button(action: onToggle) {
          Image(systemName: "chevron.right")
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(.secondary)
            .rotationEffect(.degrees(isExpanded ? 90 : 0))
            .animation(StudioMotion.snappy(reduceMotion), value: isExpanded)
            .frame(width: 16, height: 16)
        }
        .buttonStyle(.plain)
      } else {
        Spacer().frame(width: 16)
      }

      if let key = node.keyLabel {
        Text(key)
          .font(.system(size: 12, weight: .medium, design: .monospaced))
          .foregroundStyle(.primary)
        Text(":")
          .font(.system(size: 12, design: .monospaced))
          .foregroundStyle(.tertiary)
      } else {
        Text("root")
          .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
          .foregroundStyle(.secondary)
      }

      if node.isContainer {
        Text(node.typeTag)
          .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
          .foregroundStyle(typeColor)
          .padding(.horizontal, 6).padding(.vertical, 1.5)
          .background(typeColor.opacity(0.12), in: Capsule())
      } else {
        Text(node.previewText)
          .font(.system(size: 12, design: .monospaced))
          .foregroundStyle(typeColor)
          .lineLimit(1)
          .truncationMode(.tail)
      }

      Spacer(minLength: 8)

      HStack(spacing: 4) {
        Button {
          onCopyPath()
          flashCopied()
        } label: {
          Image(systemName: copied ? "checkmark" : "link")
            .font(.system(size: 10.5))
            .contentTransition(.symbolEffect(.replace))
            .symbolEffect(.bounce, value: copied)
        }
        .buttonStyle(PaneHeaderButtonStyle(highlighted: copied))
        .help(L10n.tr("Copy Path"))

        Button {
          onCopyValue()
          flashCopied()
        } label: {
          Image(systemName: "doc.on.doc")
            .font(.system(size: 10.5))
        }
        .buttonStyle(PaneHeaderButtonStyle())
        .help(L10n.tr("Copy"))
      }
      .opacity(isSelected || copied ? 0.95 : 0.25)
    }
    .padding(.horizontal, 10).padding(.vertical, 4.5)
    .background(
      RoundedRectangle(cornerRadius: 6, style: .continuous)
        .fill(isSelected ? Color.accentColor.opacity(0.12) : .clear)
        .padding(.horizontal, 4)
    )
    .contentShape(Rectangle())
    .onTapGesture {
      onSelect()
      if node.isContainer { onToggle() }
    }
  }

  private func flashCopied() {
    copied = true
    Task {
      try? await Task.sleep(for: .seconds(1.0))
      copied = false
    }
  }
}

private struct JsonTableCellView: View {
  let node: JsonTreeNode?
  let onCopy: (String) -> Void
  @State private var hovering = false
  @State private var justCopied = false

  var body: some View {
    let text = node?.copyableValueText ?? "—"
    Button {
      guard let node else { return }
      onCopy(node.copyableValueText)
      justCopied = true
      Task {
        try? await Task.sleep(for: .seconds(1.0))
        justCopied = false
      }
    } label: {
      HStack(spacing: 4) {
        Text(text)
          .font(.system(size: 12, design: .monospaced))
          .foregroundStyle(justCopied ? Color.green : (node == nil ? Color.secondary.opacity(0.6) : Color.primary))
          .lineLimit(2)
          .frame(maxWidth: .infinity, alignment: .leading)
        if node != nil && (hovering || justCopied) {
          Image(systemName: justCopied ? "checkmark" : "doc.on.doc")
            .font(.system(size: 10))
            .foregroundStyle(justCopied ? .green : .secondary)
            .contentTransition(.symbolEffect(.replace))
        }
      }
      .frame(width: 150, alignment: .leading)
      .padding(.horizontal, 10).padding(.vertical, 8)
      .background(
        RoundedRectangle(cornerRadius: 5, style: .continuous)
          .fill(justCopied ? Color.green.opacity(0.08) : hovering && node != nil ? Color.primary.opacity(0.04) : .clear)
      )
    }
    .buttonStyle(.plain)
    .disabled(node == nil)
    .onHover { hovering = $0 }
  }
}
