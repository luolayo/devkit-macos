import DevKitCore
import SwiftUI

/// Dedicated edge-to-edge vertical workbench for batch generator tools (UUID, Nano ID, Random String, ULID generate).
struct GeneratorWorkspaceView<T: ToolModule, OutputBody: View, OutputActions: View>: View {
  @Bindable var session: ToolSession<T>
  let resultStatus: PaneStatus
  let resultUsesEditor: Bool
  let itemCount: Int?
  let outputCharacterCount: Int
  @ViewBuilder let outputActions: () -> OutputActions
  @ViewBuilder let outputBody: () -> OutputBody
  @State private var showAdvanced = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var form: ToolPresentation { session.presentation }
  private var fields: [OptionField<T.Options>] {
    session.visibleFields.filter { $0.id != primaryToolField(T.self)?.id }
  }
  private var quickFieldIDs: Set<String> { ["version", "count", "length"] }
  private var advancedFields: [OptionField<T.Options>] {
    fields.filter { !quickFieldIDs.contains($0.id) }
  }

  private var entropyInfo: (bits: Int, segments: [(String, Color)], summary: String)? {
    switch session.metadata.id {
    case "uuid":
      let version = session.optionValues["version"] ?? "v4"
      if version == "v7" {
        return (74, [("48-bit ms", .indigo), ("4-bit Ver 7", .purple), ("74-bit Random", .teal)], "UUID v7 · 48-bit timestamp + 74 random bits")
      }
      return (122, [("6-bit Ver/Var", .purple), ("122-bit Random", .teal)], "UUID v4 · 122 random bits")
    case "ulid":
      return (80, [("48-bit ms", .indigo), ("80-bit Random", .teal), ("Base32", .orange)], "ULID · 26-char Crockford Base32 · 48-bit ms + 80-bit random")
    case "nanoid":
      let len = Int(session.optionValues["length"] ?? "21") ?? 21
      let count = Set(session.optionValues["alphabet"] ?? "").count
      let bits = count > 1 ? Int((Double(len) * log2(Double(count))).rounded()) : 0
      return (bits, [("\(len) chars", .blue), ("\(count) symbols", .teal)], "Nano ID · \(len) chars · ~\(bits)-bit entropy")
    case "random-string":
      let len = Int(session.optionValues["length"] ?? "24") ?? 24
      let raw = session.optionValues["alphabet"] ?? ""
      let filtered = session.optionValues["excludeSimilar"] == "true" ? raw.filter { !"0O1lI".contains($0) } : raw
      let count = Set(filtered).count
      let bits = count > 1 ? Int((Double(len) * log2(Double(count))).rounded()) : 0
      return (bits, [("\(len) chars", .blue), ("\(count) symbols", .teal)], "Random · \(len) chars · ~\(bits)-bit entropy")
    default:
      return nil
    }
  }

  private func strengthTint(bits: Int) -> Color {
    if bits >= 120 { return .green }
    if bits >= 72 { return .teal }
    if bits >= 48 { return .orange }
    return .red
  }

  var body: some View {
    VStack(spacing: WorkspaceMetrics.paneGap) {
      StudioCommandStrip {
        HStack(spacing: 12) {
          if let versionField = fields.first(where: { $0.id == "version" }),
            case .choice(let choices) = versionField.kind {
            let binding = Binding(get: { versionField.read(session.options) }, set: { versionField.write(&session.options, $0) })
            SlidingPillBar(
              options: choices.map {
                SlidingPillOption(id: $0, title: ToolOptionLabels.title($0), tint: session.metadata.category.tint)
              },
              selection: binding,
              compact: true
            )
          }

          if let countField = fields.first(where: { $0.id == "count" }) {
            let countBinding = Binding(
              get: { Int(countField.read(session.options)) ?? 5 },
              set: { countField.write(&session.options, String($0)) }
            )
            HStack(spacing: 6) {
              Text(countField.label).font(.system(size: 11.5)).foregroundStyle(.secondary)
              PresetChipBar(items: [1, 5, 10, 25].map { preset in
                PresetChipItem(id: "g-c-\(preset)", title: "\(preset)", monospaced: true, active: countBinding.wrappedValue == preset) {
                  countBinding.wrappedValue = preset
                }
              })
              if case .integer(let range) = countField.kind {
                Stepper(countField.label, value: countBinding, in: range).labelsHidden().fixedSize()
              }
            }
          }

          if let lengthField = fields.first(where: { $0.id == "length" }) {
            let lenBinding = Binding(
              get: { Int(lengthField.read(session.options)) ?? 21 },
              set: { lengthField.write(&session.options, String($0)) }
            )
            Divider().frame(height: 16)
            HStack(spacing: 6) {
              Text(lengthField.label).font(.system(size: 11.5)).foregroundStyle(.secondary)
              PresetChipBar(items: [12, 16, 21, 32].map { preset in
                PresetChipItem(id: "g-l-\(preset)", title: "\(preset)", monospaced: true, active: lenBinding.wrappedValue == preset) {
                  lenBinding.wrappedValue = preset
                }
              })
              if case .integer(let range) = lengthField.kind {
                Stepper(lengthField.label, value: lenBinding, in: range).labelsHidden().fixedSize()
              }
            }
          }

          Spacer(minLength: 4)

          if let info = entropyInfo {
            HStack(spacing: 8) {
              StudioAnimatedBadge(
                title: L10n.tr("Entropy"),
                value: "\(info.bits)b",
                symbol: "shield.lefthalf.filled",
                tint: strengthTint(bits: info.bits)
              )
              StudioAnimatedMeter(
                fraction: min(Double(info.bits) / 140.0, 1.0),
                tint: strengthTint(bits: info.bits)
              )
              .frame(width: 58)
            }
          }

          if !advancedFields.isEmpty {
            Button {
              showAdvanced.toggle()
            } label: {
              Label(L10n.tr("Parameters"), systemImage: "slider.horizontal.3")
            }
            .buttonStyle(PaneHeaderButtonStyle(highlighted: showAdvanced))
            .popover(isPresented: $showAdvanced, arrowEdge: .bottom) {
              VStack(alignment: .leading, spacing: 12) {
                ForEach(advancedFields) { field in
                  generatorFieldRow(field)
                }
              }
              .padding(16)
              .frame(width: 440)
            }
          }
        }
      }

      outputStage
        .floatingPane()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private var showsClickableItemList: Bool {
    ["uuid", "ulid", "nanoid", "random-string"].contains(session.metadata.id)
      && session.error == nil
      && session.output?.report == nil
      && (session.output?.rows.isEmpty ?? true)
  }

  private var outputStage: some View {
    let items: [String] = {
      guard showsClickableItemList, let text = session.output?.text, !text.isEmpty else { return [] }
      return text.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
    }()
    let useInteractiveList = !items.isEmpty && items.count <= 200

    return VStack(alignment: .leading, spacing: 0) {
      PaneActions(
        title: form.outputTitle,
        role: .output,
        symbol: "list.bullet.rectangle",
        format: itemCount.map { L10n.tr("Items: \($0)") }
      ) {
        outputActions()
      }

      if let error = session.error {
        ResultReportView(report: ResultReport("failure", L10n.tr("Could Not Complete Processing"), error))
        WorkspaceEmptyState(
          title: L10n.tr("Adjust the parameters and run again"),
          detail: L10n.tr("Your parameters have been preserved."),
          symbol: "slider.horizontal.3",
          tint: .secondary
        ) { EmptyView() }
      } else if let output = session.output {
        if !session.current { StaleResultBanner() }
        if let report = output.report { ResultReportView(report: report) }
        if useInteractiveList {
          GeneratorItemListView(items: items, tint: session.metadata.category.tint, isCurrent: session.current) {
            session.statusMessage = "Copied"
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
          outputBody().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        if let note = output.note {
          Text(note)
            .font(.caption)
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .overlay(alignment: .top) { Divider().opacity(0.45) }
        }
      } else {
        WorkspaceEmptyState(
          title: session.bridge.running ? L10n.tr("Generating…") : L10n.tr("Ready to Generate"),
          detail: session.bridge.running
            ? L10n.tr("Click Cancel at the top to stop processing.")
            : L10n.tr("Adjust the parameters above, then click “\(form.action)” at the top"),
          symbol: session.metadata.symbol,
          tint: session.metadata.category.tint
        ) {
          Button { session.run() } label: {
            Label(form.action, systemImage: "play.fill")
          }
          .buttonStyle(.borderedProminent)
          .disabled(session.bridge.running)
        }
      }

      if !resultUsesEditor || useInteractiveList {
        PaneFooterBar {
          PaneStatusLabel(status: resultStatus)
        } trailing: {
          if session.error == nil, outputCharacterCount > 0 {
            if let itemCount, itemCount > 0 {
              Text(L10n.tr("Items: \(itemCount)")).monospacedDigit()
              Text("·").foregroundStyle(.tertiary)
            }
            Text(L10n.tr("Characters: \(outputCharacterCount)")).monospacedDigit()
          }
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  @ViewBuilder private func generatorFieldRow(_ field: OptionField<T.Options>) -> some View {
    let stringBinding = Binding(get: { field.read(session.options) }, set: { field.write(&session.options, $0) })
    switch field.id {
    case "version":
      ToolFormRow(title: field.label) {
        if case .choice(let choices) = field.kind {
          SlidingPillBar(
            options: choices.map {
              SlidingPillOption(id: $0, title: ToolOptionLabels.title($0), tint: session.metadata.category.tint)
            },
            selection: stringBinding,
            compact: true
          )
        }
      }
    case "count":
      let intBinding = Binding(
        get: { Int(field.read(session.options)) ?? 5 },
        set: { field.write(&session.options, String($0)) }
      )
      ToolFormRow(title: field.label) {
        HStack(spacing: 10) {
          PresetChipBar(items: [1, 5, 10, 25, 50].map { preset in
            PresetChipItem(
              id: "count-\(preset)", title: "\(preset)", monospaced: true,
              active: intBinding.wrappedValue == preset
            ) { intBinding.wrappedValue = preset }
          })
          TextField(field.label, value: intBinding, format: .number.grouping(.never))
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 12, design: .monospaced))
            .frame(width: 66)
            .onSubmit { session.run() }
          if case .integer(let range) = field.kind {
            Stepper(field.label, value: intBinding, in: range).labelsHidden().fixedSize()
          }
        }
      }
    case "length":
      let intBinding = Binding(
        get: { Int(field.read(session.options)) ?? 21 },
        set: { field.write(&session.options, String($0)) }
      )
      ToolFormRow(title: field.label) {
        HStack(spacing: 10) {
          PresetChipBar(items: [12, 16, 21, 32, 64].map { preset in
            PresetChipItem(
              id: "length-\(preset)", title: "\(preset)", monospaced: true,
              active: intBinding.wrappedValue == preset
            ) { intBinding.wrappedValue = preset }
          })
          TextField(field.label, value: intBinding, format: .number.grouping(.never))
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 12, design: .monospaced))
            .frame(width: 66)
            .onSubmit { session.run() }
          if case .integer(let range) = field.kind {
            Stepper(field.label, value: intBinding, in: range).labelsHidden().fixedSize()
          }
        }
      }
    case "alphabet":
      let presets: [(String, String)] = [
        (L10n.tr("Alphanumeric"), "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"),
        (L10n.tr("URL-Safe"), "_-0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"),
        (L10n.tr("Hex"), "0123456789abcdef"),
        (L10n.tr("Digits"), "0123456789"),
      ]
      ToolFormRow(title: field.label) {
        VStack(alignment: .leading, spacing: 8) {
          TextField(field.label, text: stringBinding)
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 12.5, design: .monospaced))
          PresetChipBar(items: presets.map { title, value in
            PresetChipItem(id: title, title: title, active: stringBinding.wrappedValue == value) {
              stringBinding.wrappedValue = value
            }
          })
        }
      }
    default:
      ToolFormRow(title: field.label) {
        switch field.kind {
        case .toggle:
          Toggle(field.label, isOn: Binding(get: { field.read(session.options) == "true" }, set: { field.write(&session.options, String($0)) }))
            .labelsHidden().toggleStyle(.switch).controlSize(.small).accessibilityLabel(field.label)
        case .choice(let choices):
          Picker(field.label, selection: stringBinding) {
            ForEach(choices, id: \.self) { Text(ToolOptionLabels.title($0)).tag($0) }
          }.labelsHidden().frame(maxWidth: 260, alignment: .leading)
        case .integer(let range):
          let intBinding = Binding(
            get: { Int(field.read(session.options)) ?? range.lowerBound },
            set: { field.write(&session.options, String($0)) }
          )
          HStack(spacing: 8) {
            TextField(field.label, value: intBinding, format: .number.grouping(.never))
              .textFieldStyle(.roundedBorder).frame(width: 84)
            Stepper(field.label, value: intBinding, in: range).labelsHidden().fixedSize()
          }
        default:
          TextField(field.label, text: stringBinding)
            .textFieldStyle(.roundedBorder)
            .font(.system(.body, design: .monospaced))
        }
      }
    }
  }
}

private struct GeneratorItemListView: View {
  let items: [String]
  let tint: Color
  let isCurrent: Bool
  let onCopied: () -> Void
  @State private var copiedIndex: Int?

  var body: some View {
    ScrollView {
      LazyVStack(spacing: 6) {
        ForEach(Array(items.enumerated()), id: \.offset) { index, value in
          let copied = copiedIndex == index
          Button {
            guard isCurrent, Clipboard.copy(value) else { return }
            onCopied()
            copiedIndex = index
            Task {
              try? await Task.sleep(for: .seconds(1.1))
              if copiedIndex == index { copiedIndex = nil }
            }
          } label: {
            HStack(spacing: 12) {
              Text("\(index + 1)")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .trailing)

              Text(value)
                .font(.system(size: 13.5, weight: .medium, design: .monospaced))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)

              Image(systemName: copied ? "checkmark" : "doc.on.doc")
                .font(.system(size: 11))
                .foregroundStyle(copied ? .green : .secondary)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: copied)
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(copied ? Color.green.opacity(0.08) : Color(nsColor: .workspaceSubtleSurface))
            )
            .overlay {
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(copied ? Color.green.opacity(0.45) : .primary.opacity(0.07), lineWidth: 0.75)
            }
          }
          .buttonStyle(TactileCardButtonStyle(cornerRadius: 8, pressScale: 0.992))
          .disabled(!isCurrent)
        }
      }
      .padding(14)
    }
  }
}
