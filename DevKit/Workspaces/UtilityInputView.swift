import DevKitCore
import SwiftUI

/// Structured desktop form input pane for converters, lookups, DNS, URL/Query tools, and Mock Data.
struct UtilityInputPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>

  private var form: ToolPresentation { session.presentation }
  private var fields: [OptionField<T.Options>] {
    session.visibleFields.filter { $0.id != primaryToolField(T.self)?.id }
  }

  var body: some View {
    switch session.metadata.id {
    case "http-status":
      HttpStatusBrowserPane(session: session)
    case "mime-types":
      MimeTypesBrowserPane(session: session)
    case "url-parser":
      UrlParserStudioPane(session: session)
    case "number-base":
      NumberBaseStudioPane(session: session)
    case "unit-convert":
      UnitConvertStudioPane(session: session)
    case "css-unit":
      CssUnitStudioPane(session: session)
    case "number-format":
      NumberFormatStudioPane(session: session)
    case "dns":
      DnsStudioPane(session: session)
    default:
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          switch form.control {
          case .pairs:
            WorkbenchSection(title: form.inputTitle) {
              KeyValueEditor(text: $session.input.text)
            }
          case .template:
            WorkbenchSection(title: form.inputTitle) {
              KeyValueEditor(text: $session.input.text, kind: .template)
            }
          default:
            heroFieldSection
          }

          toolSpecificControls
        }
        .padding(18)
        .frame(maxWidth: 660, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .topLeading)
      }
    }
  }

  private var heroFieldSection: some View {
    WorkbenchSection(title: form.inputTitle) {
      TextField(form.placeholder, text: $session.input.text)
        .textFieldStyle(.roundedBorder)
        .font(.system(size: 15, design: .monospaced))
        .onSubmit { session.run() }
        .accessibilityLabel(form.inputTitle)

      if session.metadata.id == "http-status" {
        httpStatusPresets
      } else if session.metadata.id == "mime-types" {
        mimeTypePresets
      }
    }
  }

  private var httpStatusPresets: some View {
    let codes: [(Int, Color)] = [
      (200, .green), (201, .green), (204, .green),
      (301, .blue), (304, .blue),
      (400, .orange), (401, .orange), (403, .orange), (404, .orange), (422, .orange), (429, .orange),
      (500, .red), (502, .red), (503, .red),
    ]
    return PresetChipBar(items: codes.map { code, tint in
      PresetChipItem(
        id: "status-\(code)",
        title: String(code),
        monospaced: true,
        tint: tint,
        active: session.input.text.trimmingCharacters(in: .whitespacesAndNewlines) == String(code)
      ) {
        session.input.text = String(code)
        session.run()
      }
    })
  }

  private var mimeTypePresets: some View {
    let extensions = ["json", "html", "css", "js", "svg", "png", "webp", "pdf", "wasm", "mp4"]
    return PresetChipBar(items: extensions.map { ext in
      PresetChipItem(
        id: "mime-\(ext)",
        title: ".\(ext)",
        monospaced: true,
        active: session.input.text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == ext
      ) {
        session.input.text = ext
        session.run()
      }
    })
  }

  @ViewBuilder private var toolSpecificControls: some View {
    if ["number-base", "css-unit", "unit-convert"].contains(session.metadata.id),
      let fromField = fields.first(where: { $0.id == "from" }),
      let toField = fields.first(where: { $0.id == "to" }) {
      let remaining = fields.filter { $0.id != "from" && $0.id != "to" }
      WorkbenchSection(title: L10n.tr("Conversion Units")) {
        HStack(alignment: .bottom, spacing: 10) {
          unitSelector(fromField)
          Button {
            let fromVal = fromField.read(session.options)
            let toVal = toField.read(session.options)
            fromField.write(&session.options, toVal)
            toField.write(&session.options, fromVal)
          } label: {
            Image(systemName: "arrow.left.arrow.right")
              .font(.system(size: 11.5, weight: .medium))
              .frame(width: 28, height: 24)
          }
          .buttonStyle(.bordered)
          .help(L10n.tr("Swap Units"))
          .accessibilityLabel(L10n.tr("Swap Units"))
          unitSelector(toField)
        }
      }
      if !remaining.isEmpty {
        WorkbenchSection(title: L10n.tr("Parameters")) {
          ToolParameterFields(options: $session.options, fields: remaining)
        }
      }
    } else if session.metadata.id == "dns",
      let recordField = fields.first(where: { $0.id == "record" }),
      case .choice(let choices) = recordField.kind {
      let remaining = fields.filter { $0.id != "record" }
      let recordBinding = Binding(get: { recordField.read(session.options) }, set: { recordField.write(&session.options, $0) })
      WorkbenchSection(title: recordField.label) {
        PresetChipBar(items: choices.map { record in
          PresetChipItem(
            id: "dns-\(record)",
            title: record,
            monospaced: true,
            active: recordBinding.wrappedValue == record
          ) { recordBinding.wrappedValue = record }
        })
      }
      if !remaining.isEmpty {
        WorkbenchSection(title: L10n.tr("Resolver")) {
          ToolParameterFields(options: $session.options, fields: remaining)
        }
      }
    } else if !fields.isEmpty {
      WorkbenchSection(title: L10n.tr("Parameters")) {
        ToolParameterFields(options: $session.options, fields: fields)
      }
    }
  }

  @ViewBuilder private func unitSelector(_ field: OptionField<T.Options>) -> some View {
    let binding = Binding(get: { field.read(session.options) }, set: { field.write(&session.options, $0) })
    if case .choice(let choices) = field.kind {
      VStack(alignment: .leading, spacing: 5) {
        Text(field.label).font(.system(size: 11.5)).foregroundStyle(.secondary)
        if choices.count <= 4 {
          Picker(field.label, selection: binding) {
            ForEach(choices, id: \.self) { Text(ToolOptionLabels.title($0)).tag($0) }
          }
          .labelsHidden()
          .pickerStyle(.segmented)
        } else {
          Picker(field.label, selection: binding) {
            ForEach(choices, id: \.self) { Text(ToolOptionLabels.title($0)).tag($0) }
          }
          .labelsHidden()
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
