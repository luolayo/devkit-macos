import DevKitCore
import SwiftUI

/// Dedicated 8-mode strip & contextual query/TypeScript controls for JSON Workspace.
struct JsonModeStrip<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>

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

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if let opField, case .choice(let choices) = opField.kind {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 5) {
            ForEach(choices, id: \.self) { mode in
              let active = operationBinding.wrappedValue == mode
              Button {
                operationBinding.wrappedValue = mode
              } label: {
                HStack(spacing: 5) {
                  if let symbol = ToolOptionLabels.symbol(mode) {
                    Image(systemName: symbol)
                      .font(.system(size: 11, weight: .medium))
                  }
                  Text(ToolOptionLabels.title(mode))
                    .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                }
                .foregroundStyle(active ? Color.accentColor : .primary.opacity(0.85))
                .padding(.horizontal, 10).padding(.vertical, 5.5)
                .background(
                  RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(active ? Color.accentColor.opacity(0.14) : Color(nsColor: .workspaceSubtleSurface))
                )
                .overlay {
                  RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(active ? Color.accentColor.opacity(0.45) : .primary.opacity(0.07), lineWidth: 0.75)
                }
              }
              .buttonStyle(.plain)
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
            Picker(syntaxField.label, selection: syntaxBinding) {
              ForEach(syntaxes, id: \.self) { Text(ToolOptionLabels.title($0)).tag($0) }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .fixedSize()
          }
          TextField(isPointer ? "/users/0/name" : "$.users[0].name", text: pathBinding)
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 12.5, design: .monospaced))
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
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
          TextField("Root", text: nameBinding)
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 12.5, design: .monospaced))
            .frame(maxWidth: 220)
            .onSubmit { session.run() }
          Spacer()
        }
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 8)
    .flushWorkbenchRibbon()
  }
}
