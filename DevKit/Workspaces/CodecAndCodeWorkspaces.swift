import DevKitCore
import SwiftUI

// MARK: - Base64 & URL Codec Bar

struct CodecCommandBar<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var swapAngle: Double = 0

  private var opField: OptionField<T.Options>? { T.fields.first { $0.id == "operation" } }
  private var opBinding: Binding<String> {
    Binding(get: { opField?.read(session.options) ?? "encode" }, set: { opField?.write(&session.options, $0) })
  }

  private var directionLabel: String {
    let decoding = opBinding.wrappedValue == "decode"
    if session.metadata.id == "base64" {
      return decoding ? L10n.tr("Base64 → Text") : L10n.tr("Text → Base64")
    }
    return decoding ? L10n.tr("URL-Encoded → Text") : L10n.tr("Text → URL-Encoded")
  }

  var body: some View {
    HStack(spacing: 12) {
      HStack(spacing: 8) {
        Text(directionLabel)
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(.primary)
          .contentTransition(.interpolate)

        Button {
          withAnimation(StudioMotion.bouncy(reduceMotion)) {
            swapAngle += 180
            let next = opBinding.wrappedValue == "decode" ? "encode" : "decode"
            let resultText = session.current ? session.output?.text : nil
            opBinding.wrappedValue = next
            if let resultText, !resultText.isEmpty {
              session.input.text = resultText
            }
          }
        } label: {
          HStack(spacing: 5) {
            Image(systemName: "arrow.left.arrow.right")
              .font(.system(size: 11, weight: .semibold))
              .rotationEffect(.degrees(swapAngle))
            Text(L10n.tr("Swap"))
              .font(.system(size: 11.5, weight: .medium))
          }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .help(L10n.tr("Reverse direction and reuse current output if available"))
      }

      Divider().frame(height: 16)

      if session.metadata.id == "base64" {
        if let urlSafeField = T.fields.first(where: { $0.id == "urlSafe" }) {
          Toggle(urlSafeField.label, isOn: Binding(
            get: { urlSafeField.read(session.options) == "true" },
            set: { urlSafeField.write(&session.options, String($0)) }
          ))
          .toggleStyle(.switch)
          .controlSize(.small)
          .font(.system(size: 12))
        }
        if opBinding.wrappedValue == "encode",
          let paddingField = T.fields.first(where: { $0.id == "padding" }) {
          Toggle(paddingField.label, isOn: Binding(
            get: { paddingField.read(session.options) == "true" },
            set: { paddingField.write(&session.options, String($0)) }
          ))
          .toggleStyle(.switch)
          .controlSize(.small)
          .font(.system(size: 12))
        }
      } else if session.metadata.id == "url-codec",
        let modeField = T.fields.first(where: { $0.id == "mode" }),
        case .choice(let modes) = modeField.kind {
        let modeBinding = Binding(
          get: { modeField.read(session.options) },
          set: { modeField.write(&session.options, $0) }
        )
        SlidingPillBar(
          options: modes.map {
            SlidingPillOption(id: $0, title: ToolOptionLabels.title($0), tint: .orange)
          },
          selection: modeBinding,
          compact: true
        )
      }

      Spacer(minLength: 4)

      if !session.input.text.isEmpty {
        StudioAnimatedBadge(
          title: L10n.tr("Input"),
          value: "\(session.input.text.utf8.count) B",
          tint: .orange
        )
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 8)
    .flushWorkbenchRibbon()
  }
}

struct CodecLivePreviewView: View {
  let toolID: String
  let inputText: String
  let optionValues: [String: String]
  let fontSize: CGFloat
  let onCopied: () -> Void
  @State private var copied = false

  private var computed: Result<String, ToolFailure> {
    let op = optionValues["operation"] ?? "encode"
    if toolID == "base64" {
      if op == "decode" {
        let urlSafe = optionValues["urlSafe"] == "true"
        do {
          let data = try Base64Codec.decode(inputText, urlSafe: urlSafe)
          guard let text = String(data: data, encoding: .utf8) else {
            return .failure(ToolFailure(L10n.tr("Decoded bytes are not valid UTF-8 text.")))
          }
          return .success(text)
        } catch let failure as ToolFailure {
          return .failure(failure)
        } catch {
          return .failure(ToolFailure(error.localizedDescription))
        }
      } else {
        var encoded = Data(inputText.utf8).base64EncodedString()
        if optionValues["urlSafe"] == "true" {
          encoded = encoded.replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
        }
        if optionValues["padding"] == "false" {
          encoded = encoded.replacingOccurrences(of: "=", with: "")
        }
        return .success(encoded)
      }
    } else {
      let mode = optionValues["mode"] ?? "component"
      if op == "decode" {
        let value = mode == "form" ? inputText.replacingOccurrences(of: "+", with: " ") : inputText
        guard let decoded = value.removingPercentEncoding else {
          return .failure(ToolFailure(L10n.tr("Invalid percent encoding, or the decoded bytes are not UTF-8.")))
        }
        return .success(decoded)
      }
      var allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
      if mode == "form" {
        allowed.remove(charactersIn: "~")
        allowed.insert(charactersIn: "*")
      }
      if mode == "url" {
        allowed.formUnion(CharacterSet(charactersIn: ":/?#[]@!$&'()*+,;="))
      }
      var encoded = inputText.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
      if mode == "form" { encoded = encoded.replacingOccurrences(of: "%20", with: "+") }
      return .success(encoded)
    }
  }

  var body: some View {
    switch computed {
    case .failure(let err):
      VStack(spacing: 0) {
        ResultReportView(report: ResultReport("failure", L10n.tr("Live Decode Preview"), err.localizedDescription))
        Spacer()
      }
    case .success(let previewText):
      let inBytes = inputText.utf8.count
      let outBytes = previewText.utf8.count
      VStack(alignment: .leading, spacing: 12) {
        HStack(spacing: 8) {
          StudioAnimatedBadge(title: L10n.tr("Input"), value: "\(inBytes) B", tint: .secondary)
          Image(systemName: "arrow.right")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.tertiary)
          StudioAnimatedBadge(title: L10n.tr("Result"), value: "\(outBytes) B", tint: .orange)
          Spacer()
          Button {
            guard Clipboard.copy(previewText) else { return }
            onCopied()
            copied = true
            Task {
              try? await Task.sleep(for: .seconds(1.2))
              copied = false
            }
          } label: {
            Label(copied ? L10n.tr("Copied") : L10n.tr("Copy"), systemImage: copied ? "checkmark" : "doc.on.doc")
              .contentTransition(.symbolEffect(.replace))
          }
          .buttonStyle(PaneHeaderButtonStyle(highlighted: copied))
          .disabled(previewText.isEmpty)
        }
        .padding(.horizontal, 14).padding(.top, 12)

        ScrollView {
          Text(previewText.isEmpty ? L10n.tr("(Empty value)") : previewText)
            .font(.system(size: fontSize, design: .monospaced))
            .foregroundStyle(previewText.isEmpty ? .tertiary : .primary)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
        }
        .padding(.horizontal, 14).padding(.bottom, 14)
      }
    }
  }
}

// MARK: - Code Format & Minify Bar

struct CodeLanguageBar<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>

  private var langField: OptionField<T.Options>? { T.fields.first { $0.id == "language" } }
  private var indentField: OptionField<T.Options>? { T.fields.first { $0.id == "indent" } }
  private var dialectField: OptionField<T.Options>? { T.fields.first { $0.id == "dialect" } }

  private var langBinding: Binding<String> {
    Binding(get: { langField?.read(session.options) ?? "javascript" }, set: { langField?.write(&session.options, $0) })
  }

  private func langTint(_ lang: String) -> Color {
    switch lang {
    case "javascript": .yellow
    case "typescript": .blue
    case "html": .orange
    case "css": .purple
    case "sql": .teal
    default: .secondary
    }
  }

  var body: some View {
    HStack(spacing: 10) {
      if let langField, case .choice(let languages) = langField.kind {
        SlidingPillBar(
          options: languages.map { lang in
            SlidingPillOption(
              id: lang,
              title: ToolOptionLabels.title(lang),
              symbol: "chevron.left.forwardslash.chevron.right",
              tint: langTint(lang)
            )
          },
          selection: langBinding,
          scrollable: true,
          compact: true
        )
      }

      Spacer(minLength: 8)

      if session.metadata.id == "code-format" {
        if langBinding.wrappedValue == "sql", let dialectField, case .choice(let dialects) = dialectField.kind {
          let binding = Binding(get: { dialectField.read(session.options) }, set: { dialectField.write(&session.options, $0) })
          Picker(dialectField.label, selection: binding) {
            ForEach(dialects, id: \.self) { Text(ToolOptionLabels.title($0)).tag($0) }
          }
          .labelsHidden()
          .fixedSize()
        }

        if let indentField {
          let indentBinding = Binding(
            get: { Int(indentField.read(session.options)) ?? 2 },
            set: { indentField.write(&session.options, String($0)) }
          )
          HStack(spacing: 6) {
            Text(indentField.label).font(.system(size: 11.5)).foregroundStyle(.secondary)
            SlidingPillBar(
              options: [2, 4, 8].map {
                SlidingPillOption(id: $0, title: "\($0)", tint: .orange)
              },
              selection: indentBinding,
              compact: true
            )
          }
        }
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 8)
    .flushWorkbenchRibbon()
  }
}

// MARK: - QR Code Generate Studio Input

struct QrGenerateInputPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  var editingBegan: () -> Void = {}
  var editorState: EditorViewState? = nil

  private var correctionField: OptionField<T.Options>? { T.fields.first { $0.id == "correction" } }
  private var scaleField: OptionField<T.Options>? { T.fields.first { $0.id == "scale" } }

  var body: some View {
    VStack(spacing: 0) {
      CodeEditor(
        text: $session.input.text,
        label: session.presentation.inputTitle,
        language: .plain,
        contentSettled: session.refreshLayout,
        editingBegan: editingBegan,
        state: editorState
      )
      .overlay {
        if session.input.text.isEmpty {
          WorkspaceEmptyState(
            title: L10n.tr("Start with some content"),
            detail: session.presentation.placeholder,
            symbol: "qrcode",
            tint: .orange
          ) {
            HStack(spacing: 8) {
              Button { session.useExample() } label: { Label(L10n.tr("Load Example"), systemImage: "lightbulb") }
              Button { session.paste() } label: { Label(L10n.tr("Paste"), systemImage: "doc.on.clipboard") }
            }
          }
          .padding(.bottom, 28)
        }
      }

      Divider().opacity(0.6)

      VStack(alignment: .leading, spacing: 10) {
        if let correctionField, case .choice(let levels) = correctionField.kind {
          let binding = Binding(get: { correctionField.read(session.options) }, set: { correctionField.write(&session.options, $0) })
          ToolFormRow(title: correctionField.label) {
            PresetChipBar(items: levels.map { level in
              PresetChipItem(
                id: "qr-\(level)",
                title: ToolOptionLabels.title(level),
                active: binding.wrappedValue == level
              ) { binding.wrappedValue = level }
            })
          }
        }

        if let scaleField, case .integer(let range) = scaleField.kind {
          let binding = Binding(
            get: { Double(Int(scaleField.read(session.options)) ?? 10) },
            set: { scaleField.write(&session.options, String(Int($0.rounded()))) }
          )
          ToolFormRow(title: scaleField.label) {
            HStack(spacing: 10) {
              Slider(value: binding, in: Double(range.lowerBound)...Double(range.upperBound), step: 1)
              Text("\(Int(binding.wrappedValue)) px")
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .trailing)
            }
          }
        }
      }
      .padding(14)
      .background(Color(nsColor: .workspaceSubtleSurface))
    }
  }
}

// MARK: - SVG Preview Backdrop Switcher

struct SvgPreviewContainer: View {
  let html: String
  let toolID: String
  @State private var backdrop = "checker"
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Text(L10n.tr("Canvas"))
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(.secondary)
        SlidingPillBar(
          options: [
            SlidingPillOption(id: "checker", title: L10n.tr("Grid"), symbol: "checkerboard.rectangle", tint: .orange),
            SlidingPillOption(id: "light", title: L10n.tr("Light"), symbol: "sun.max", tint: .orange),
            SlidingPillOption(id: "dark", title: L10n.tr("Dark"), symbol: "moon.fill", tint: .orange),
          ],
          selection: $backdrop,
          compact: true
        )
        Spacer()
      }
      .padding(.horizontal, 12).padding(.vertical, 7)
      .background(Color(nsColor: .workspaceSubtleSurface))
      .overlay(alignment: .bottom) { Divider().opacity(0.5) }

      ZStack {
        if backdrop == "checker" {
          CheckerboardBackground(tileSize: 10)
        } else if backdrop == "light" {
          Color.white
        } else {
          Color(white: 0.12)
        }
        SafePreview(html: html, toolID: toolID)
      }
      .animation(StudioMotion.snappy(reduceMotion), value: backdrop)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}

// MARK: - cURL & Cookie Bar

struct CurlAndCookieBar<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>

  var body: some View {
    HStack(spacing: 10) {
      if session.metadata.id == "curl-convert" {
        Text(L10n.tr("Presets"))
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(.secondary)
        PresetChipBar(items: [
          PresetChipItem(id: "curl-get", title: "GET") {
            session.input.text = "curl 'https://api.example.com/users?page=1' -H 'Accept: application/json'"
          },
          PresetChipItem(id: "curl-post", title: "POST JSON") {
            session.input.text = "curl 'https://example.com/api' -X POST -H 'Content-Type: application/json' -d '{\"hello\":\"world\"}'"
          },
        ])
      } else {
        Text(L10n.tr("Presets"))
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(.secondary)
        PresetChipBar(items: [
          PresetChipItem(id: "cookie-set", title: "Set-Cookie") {
            session.input.text = "session=example; Path=/; HttpOnly; Secure; SameSite=Lax"
          },
          PresetChipItem(id: "cookie-req", title: "Cookie Header") {
            session.input.text = "theme=dark; lang=zh-Hans; session=abc123"
          },
        ])
      }
      Spacer(minLength: 4)
    }
    .padding(.horizontal, 14).padding(.vertical, 7)
    .flushWorkbenchRibbon()
  }
}
