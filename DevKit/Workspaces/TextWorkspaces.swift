import DevKitCore
import SwiftUI

// MARK: - Regex Tester Bar

struct RegexCommandBar<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var patternField: OptionField<T.Options>? { T.fields.first { $0.id == "pattern" } }
  private var flagsField: OptionField<T.Options>? { T.fields.first { $0.id == "flags" } }
  private var replacementField: OptionField<T.Options>? { T.fields.first { $0.id == "replacement" } }

  private var patternBinding: Binding<String> {
    Binding(get: { patternField?.read(session.options) ?? "" }, set: { patternField?.write(&session.options, $0) })
  }
  private var flagsBinding: Binding<String> {
    Binding(get: { flagsField?.read(session.options) ?? "" }, set: { flagsField?.write(&session.options, $0) })
  }
  private var replacementBinding: Binding<String> {
    Binding(get: { replacementField?.read(session.options) ?? "" }, set: { replacementField?.write(&session.options, $0) })
  }

  private var flagItems: [(String, String)] {
    [
      ("g", L10n.tr("Global match")),
      ("i", L10n.tr("Case insensitive")),
      ("m", L10n.tr("Multiline")),
      ("s", L10n.tr("Dot matches newline")),
      ("u", L10n.tr("Unicode")),
    ]
  }

  private var presets: [(title: String, pattern: String)] {
    [
      ("Email", #"([\w.-]+)@([\w.-]+)"#),
      ("URL", #"https?://[^\s/$.?#].[^\s]*"#),
      ("IPv4", #"\b(?:\d{1,3}\.){3}\d{1,3}\b"#),
      ("ISO Date", #"\d{4}-\d{2}-\d{2}"#),
    ]
  }

  private var liveMatchCount: Int? {
    let pattern = patternBinding.wrappedValue
    let text = session.input.text
    guard !pattern.isEmpty, !text.isEmpty, text.utf8.count <= 32_768 else { return nil }
    let flags = flagsBinding.wrappedValue
    var opts: NSRegularExpression.Options = []
    if flags.contains("i") { opts.insert(.caseInsensitive) }
    if flags.contains("m") { opts.insert(.anchorsMatchLines) }
    if flags.contains("s") { opts.insert(.dotMatchesLineSeparators) }
    guard let regex = try? NSRegularExpression(pattern: pattern, options: opts) else { return nil }
    let range = NSRange(location: 0, length: (text as NSString).length)
    if flags.contains("g") {
      return regex.numberOfMatches(in: text, range: range)
    }
    return regex.firstMatch(in: text, range: range) == nil ? 0 : 1
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 8) {
        HStack(spacing: 6) {
          Text("/")
            .font(.system(size: 14, weight: .semibold, design: .monospaced))
            .foregroundStyle(.teal)
          TextField(L10n.tr("Expression"), text: patternBinding)
            .textFieldStyle(.plain)
            .font(.system(size: 13, design: .monospaced))
            .onSubmit { session.run() }
            .accessibilityLabel(L10n.tr("Expression"))
          Text("/")
            .font(.system(size: 14, weight: .semibold, design: .monospaced))
            .foregroundStyle(.teal)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
        }

        if let matches = liveMatchCount {
          Text(L10n.tr("Matches: \(matches)"))
            .font(.system(size: 11, weight: .semibold))
            .monospacedDigit()
            .contentTransition(.numericText())
            .foregroundStyle(matches > 0 ? Color.teal : .secondary)
            .padding(.horizontal, 8).padding(.vertical, 3.5)
            .background((matches > 0 ? Color.teal : Color.secondary).opacity(0.12), in: Capsule())
            .animation(StudioMotion.snappy(reduceMotion), value: matches)
        }

        HStack(spacing: 4) {
          ForEach(flagItems, id: \.0) { flag, hint in
            let active = flagsBinding.wrappedValue.contains(flag)
            Button {
              withAnimation(StudioMotion.snappy(reduceMotion)) {
                toggleFlag(flag)
              }
            } label: {
              Text(flag)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(active ? Color.accentColor : .secondary)
                .frame(width: 24, height: 24)
                .background(
                  RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(active ? Color.accentColor.opacity(0.14) : Color(nsColor: .workspaceSubtleSurface))
                )
                .overlay {
                  RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(active ? Color.accentColor.opacity(0.45) : .primary.opacity(0.08), lineWidth: 0.75)
                }
            }
            .buttonStyle(TactileCardButtonStyle(cornerRadius: 6, pressScale: 0.94))
            .help(hint)
          }
        }

        Divider().frame(height: 16)

        Menu {
          ForEach(presets, id: \.title) { item in
            Button(item.title) { patternBinding.wrappedValue = item.pattern }
          }
        } label: {
          Label(L10n.tr("Presets"), systemImage: "bookmark")
            .font(.system(size: 11.5, weight: .medium))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
      }

      if session.operation == "replace" {
        HStack(spacing: 8) {
          HStack(spacing: 8) {
            Image(systemName: "arrow.turn.down.right")
              .font(.system(size: 11.5, weight: .medium))
              .foregroundStyle(.secondary)
            TextField(L10n.tr("Leave empty to delete matches"), text: replacementBinding)
              .textFieldStyle(.plain)
              .font(.system(size: 13, design: .monospaced))
              .onSubmit { session.run() }
              .accessibilityLabel(L10n.tr("Replace With"))
          }
          .padding(.horizontal, 10).padding(.vertical, 6)
          .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
          .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
              .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
          }
          Text("$1 · $&")
            .font(.system(size: 10.5, design: .monospaced))
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 6).padding(.vertical, 3)
            .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 5))
        }
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 9)
    .flushWorkbenchRibbon()
  }

  private func toggleFlag(_ flag: String) {
    var current = flagsBinding.wrappedValue
    if current.contains(flag) {
      current.removeAll { String($0) == flag }
    } else {
      current.append(flag)
    }
    flagsBinding.wrappedValue = current
  }
}

// MARK: - Find and Replace Bar

struct FindReplaceBar<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>

  private var searchField: OptionField<T.Options>? { T.fields.first { $0.id == "search" } }
  private var replaceField: OptionField<T.Options>? { T.fields.first { $0.id == "replacement" } }
  private var regexField: OptionField<T.Options>? { T.fields.first { $0.id == "regex" } }
  private var flagsField: OptionField<T.Options>? { T.fields.first { $0.id == "flags" } }

  private var searchBinding: Binding<String> {
    Binding(get: { searchField?.read(session.options) ?? "" }, set: { searchField?.write(&session.options, $0) })
  }
  private var replaceBinding: Binding<String> {
    Binding(get: { replaceField?.read(session.options) ?? "" }, set: { replaceField?.write(&session.options, $0) })
  }
  private var regexBinding: Binding<Bool> {
    Binding(get: { regexField?.read(session.options) == "true" }, set: { regexField?.write(&session.options, String($0)) })
  }
  private var flagsBinding: Binding<String> {
    Binding(get: { flagsField?.read(session.options) ?? "" }, set: { flagsField?.write(&session.options, $0) })
  }

  var body: some View {
    VStack(spacing: 8) {
      HStack(spacing: 8) {
        HStack(spacing: 8) {
          Image(systemName: "magnifyingglass")
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
          TextField(L10n.tr("Find"), text: searchBinding)
            .textFieldStyle(.plain)
            .font(.system(size: 13, design: .monospaced))
            .onSubmit { session.run() }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
        }

        Button {
          regexBinding.wrappedValue.toggle()
        } label: {
          Text(".*")
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .foregroundStyle(regexBinding.wrappedValue ? Color.accentColor : .secondary)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(
              RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(regexBinding.wrappedValue ? Color.accentColor.opacity(0.14) : Color(nsColor: .workspaceSubtleSurface))
            )
            .overlay {
              RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(regexBinding.wrappedValue ? Color.accentColor.opacity(0.45) : .primary.opacity(0.08), lineWidth: 0.75)
            }
        }
        .buttonStyle(.plain)
        .help(L10n.tr("Regex Mode"))

        if regexBinding.wrappedValue {
          HStack(spacing: 4) {
            ForEach(["g", "i", "m"], id: \.self) { flag in
              let active = flagsBinding.wrappedValue.contains(flag)
              Button {
                var value = flagsBinding.wrappedValue
                if value.contains(flag) { value.removeAll { String($0) == flag } } else { value.append(flag) }
                flagsBinding.wrappedValue = value
              } label: {
                Text(flag)
                  .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                  .foregroundStyle(active ? Color.accentColor : .secondary)
                  .frame(width: 24, height: 24)
                  .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                      .fill(active ? Color.accentColor.opacity(0.14) : Color(nsColor: .workspaceSubtleSurface))
                  )
              }
              .buttonStyle(.plain)
            }
          }
        }
      }

      HStack(spacing: 8) {
        Image(systemName: "arrow.2.squarepath")
          .font(.system(size: 12))
          .foregroundStyle(.secondary)
        TextField(L10n.tr("Replace"), text: replaceBinding)
          .textFieldStyle(.plain)
          .font(.system(size: 13, design: .monospaced))
          .onSubmit { session.run() }
      }
      .padding(.horizontal, 10).padding(.vertical, 6)
      .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 9)
    .flushWorkbenchRibbon()
  }
}

// MARK: - Text Case Style Bar

struct TextCaseStyleBar<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>

  private var modeField: OptionField<T.Options>? { T.fields.first { $0.id == "mode" } }
  private var modeBinding: Binding<String> {
    Binding(get: { modeField?.read(session.options) ?? "camelCase" }, set: { modeField?.write(&session.options, $0) })
  }

  private var samples: [(String, String)] {
    [
      ("camelCase", "helloWorld"),
      ("PascalCase", "HelloWorld"),
      ("snake_case", "hello_world"),
      ("kebab-case", "hello-world"),
      ("UPPERCASE", "HELLO WORLD"),
      ("lowercase", "hello world"),
    ]
  }

  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        ForEach(samples, id: \.0) { mode, preview in
          let active = modeBinding.wrappedValue == mode
          Button {
            modeBinding.wrappedValue = mode
          } label: {
            VStack(alignment: .leading, spacing: 2) {
              Text(ToolOptionLabels.title(mode))
                .font(.system(size: 11, weight: active ? .semibold : .medium))
                .foregroundStyle(active ? Color.accentColor : .primary)
              Text(preview)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(active ? Color.accentColor.opacity(0.85) : .secondary)
            }
            .padding(.horizontal, 11).padding(.vertical, 7)
            .background(
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(active ? Color.accentColor.opacity(0.14) : Color(nsColor: .workspaceSubtleSurface))
            )
            .overlay {
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(active ? Color.accentColor.opacity(0.5) : .primary.opacity(0.08), lineWidth: 0.75)
            }
          }
          .buttonStyle(.plain)
        }
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 8)
    .flushWorkbenchRibbon()
  }
}

// MARK: - Line Operations Bar

struct TextLinesBar<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>

  private var modeField: OptionField<T.Options>? { T.fields.first { $0.id == "mode" } }
  private var prefixField: OptionField<T.Options>? { T.fields.first { $0.id == "prefix" } }
  private var suffixField: OptionField<T.Options>? { T.fields.first { $0.id == "suffix" } }

  private var modeBinding: Binding<String> {
    Binding(get: { modeField?.read(session.options) ?? "deduplicate" }, set: { modeField?.write(&session.options, $0) })
  }

  private var symbols: [String: String] {
    [
      "deduplicate": "line.3.horizontal.decrease",
      "sort": "arrow.up",
      "reverse-sort": "arrow.down",
      "remove-empty": "text.badge.minus",
      "number": "list.number",
      "affix": "text.insert",
    ]
  }

  private var inputLineCount: Int {
    guard !session.input.text.isEmpty else { return 0 }
    return session.input.text.components(separatedBy: "\n").count
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 10) {
        if let modeField, case .choice(let choices) = modeField.kind {
          SlidingPillBar(
            options: choices.map { mode in
              SlidingPillOption(
                id: mode,
                title: ToolOptionLabels.title(mode),
                symbol: symbols[mode] ?? "text.alignleft",
                tint: .teal
              )
            },
            selection: modeBinding,
            scrollable: true,
            compact: true
          )
        }

        if inputLineCount > 0 {
          StudioAnimatedBadge(title: L10n.tr("Lines"), value: "\(inputLineCount)", tint: .teal)
        }
      }

      if modeBinding.wrappedValue == "affix", let prefixField, let suffixField {
        Divider().opacity(0.45)
        HStack(spacing: 12) {
          HStack(spacing: 6) {
            Text(prefixField.label).font(.system(size: 11.5)).foregroundStyle(.secondary)
            TextField(prefixField.label, text: Binding(
              get: { prefixField.read(session.options) },
              set: { prefixField.write(&session.options, $0) }
            ))
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 12, design: .monospaced))
            .onSubmit { session.run() }
          }
          HStack(spacing: 6) {
            Text(suffixField.label).font(.system(size: 11.5)).foregroundStyle(.secondary)
            TextField(suffixField.label, text: Binding(
              get: { suffixField.read(session.options) },
              set: { suffixField.write(&session.options, $0) }
            ))
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 12, design: .monospaced))
            .onSubmit { session.run() }
          }
        }
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 8)
    .flushWorkbenchRibbon()
  }
}

/// Live 6-style naming conversion gallery for Naming and Case.
struct LiveTextCaseGalleryView: View {
  let text: String
  let activeMode: String
  let onSelectMode: (String) -> Void
  let onCopied: () -> Void
  @State private var copiedMode: String?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var modes: [String] {
    ["camelCase", "PascalCase", "snake_case", "kebab-case", "UPPERCASE", "lowercase"]
  }

  private func convert(_ mode: String) -> String {
    if mode == "UPPERCASE" { return text.uppercased() }
    if mode == "lowercase" { return text.lowercased() }
    let spaced = text.replacingOccurrences(
      of: "([a-z0-9])([A-Z])", with: "$1 $2", options: .regularExpression
    ).replacingOccurrences(of: "([A-Z])([A-Z][a-z])", with: "$1 $2", options: .regularExpression)
    let words = spaced.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.map { $0.lowercased() }
    let capitalized = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }
    switch mode {
    case "snake_case": return words.joined(separator: "_")
    case "kebab-case": return words.joined(separator: "-")
    case "PascalCase": return capitalized.joined()
    default: return (words.first ?? "") + capitalized.dropFirst().joined()
    }
  }

  var body: some View {
    ScrollView {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 10)], spacing: 10) {
        ForEach(modes, id: \.self) { mode in
          let result = convert(mode)
          let active = activeMode == mode
          let copied = copiedMode == mode
          VStack(alignment: .leading, spacing: 8) {
            HStack {
              Text(ToolOptionLabels.title(mode))
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(active ? Color.accentColor : .secondary)
              Spacer()
              Button {
                if Clipboard.copy(result) {
                  onCopied()
                  copiedMode = mode
                  Task {
                    try? await Task.sleep(for: .seconds(1.2))
                    if copiedMode == mode { copiedMode = nil }
                  }
                }
              } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                  .font(.system(size: 11))
                  .foregroundStyle(copied ? Color.green : .secondary)
                  .contentTransition(.symbolEffect(.replace))
                  .symbolEffect(.bounce, value: copied)
              }
              .buttonStyle(.plain)
              .disabled(result.isEmpty)
            }
            Text(result.isEmpty ? "—" : result)
              .font(.system(size: 13.5, weight: .medium, design: .monospaced))
              .foregroundStyle(result.isEmpty ? .tertiary : .primary)
              .lineLimit(2)
              .textSelection(.enabled)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(12)
          .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .fill(active ? Color.accentColor.opacity(0.08) : Color(nsColor: .workspaceSubtleSurface))
          )
          .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .strokeBorder(active ? Color.accentColor.opacity(0.45) : .primary.opacity(0.08), lineWidth: active ? 1.25 : 0.75)
          }
          .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
          .animation(StudioMotion.snappy(reduceMotion), value: active)
          .onTapGesture {
            withAnimation(StudioMotion.snappy(reduceMotion)) {
              onSelectMode(mode)
            }
          }
        }
      }
      .padding(16)
    }
  }
}

struct RegexLivePreviewView: View {
  let text: String
  let pattern: String
  let flags: String
  let operation: String
  let replacement: String
  let fontSize: CGFloat
  let onCopied: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var copied = false

  private struct MatchItem: Identifiable {
    let id: Int
    let range: NSRange
    let fullMatch: String
    let groups: [String]
  }

  private var compiled: Result<NSRegularExpression, Error> {
    var opts: NSRegularExpression.Options = []
    if flags.contains("i") { opts.insert(.caseInsensitive) }
    if flags.contains("m") { opts.insert(.anchorsMatchLines) }
    if flags.contains("s") { opts.insert(.dotMatchesLineSeparators) }
    do {
      return .success(try NSRegularExpression(pattern: pattern, options: opts))
    } catch {
      return .failure(error)
    }
  }

  private func matches(using regex: NSRegularExpression) -> [MatchItem] {
    let nsText = text as NSString
    let searchRange = NSRange(location: 0, length: nsText.length)
    let raw: [NSTextCheckingResult]
    if flags.contains("g") {
      raw = regex.matches(in: text, range: searchRange)
    } else if let first = regex.firstMatch(in: text, range: searchRange) {
      raw = [first]
    } else {
      raw = []
    }
    return raw.prefix(120).enumerated().map { idx, res in
      let full = res.range.location != NSNotFound ? nsText.substring(with: res.range) : ""
      var groups: [String] = []
      if res.numberOfRanges > 1 {
        for g in 1..<res.numberOfRanges {
          let r = res.range(at: g)
          groups.append(r.location != NSNotFound ? nsText.substring(with: r) : "")
        }
      }
      return MatchItem(id: idx, range: res.range, fullMatch: full, groups: groups)
    }
  }

  private func highlightedAttributedText(items: [MatchItem]) -> AttributedString {
    var attributed = AttributedString(text)
    let palette: [Color] = [.teal, .blue, .indigo, .orange]
    for (idx, item) in items.enumerated() {
      guard item.range.length > 0,
        let swiftRange = Range(item.range, in: text),
        let attrLower = AttributedString.Index(swiftRange.lowerBound, within: attributed),
        let attrUpper = AttributedString.Index(swiftRange.upperBound, within: attributed)
      else { continue }
      let tint = palette[idx % palette.count]
      attributed[attrLower..<attrUpper].backgroundColor = tint.opacity(0.24)
      attributed[attrLower..<attrUpper].foregroundColor = tint
    }
    return attributed
  }

  var body: some View {
    switch compiled {
    case .failure(let error):
      VStack(spacing: 0) {
        ResultReportView(report: ResultReport("failure", L10n.tr("Invalid Regular Expression"), error.localizedDescription))
        Spacer()
      }
    case .success(let regex):
      let items = text.utf8.count <= 32_768 ? matches(using: regex) : []
      let replacedText: String? = {
        guard operation == "replace", text.utf8.count <= 32_768 else { return nil }
        let nsRange = NSRange(location: 0, length: (text as NSString).length)
        return regex.stringByReplacingMatches(in: text, options: [], range: nsRange, withTemplate: replacement)
      }()

      ScrollView {
        VStack(alignment: .leading, spacing: 12) {
          HStack(spacing: 8) {
            StudioAnimatedBadge(
              title: L10n.tr("Matches"),
              value: "\(items.count)",
              symbol: "checkmark.circle.fill",
              tint: items.isEmpty ? .secondary : .teal
            )
            if let replacedText {
              Spacer()
              Button {
                guard Clipboard.copy(replacedText) else { return }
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
            }
          }

          VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("Highlighted Matches"))
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(.secondary)
            Text(highlightedAttributedText(items: items))
              .font(.system(size: fontSize, design: .monospaced))
              .textSelection(.enabled)
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(12)
              .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
              .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                  .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
              }
          }

          if let replacedText {
            VStack(alignment: .leading, spacing: 8) {
              Text(L10n.tr("Replacement Preview"))
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
              Text(replacedText)
                .font(.system(size: fontSize, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay {
                  RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.teal.opacity(0.32), lineWidth: 0.75)
                }
            }
          }

          if !items.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
              Text(L10n.tr("Captured Matches"))
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
              ForEach(items.prefix(24)) { item in
                VStack(alignment: .leading, spacing: 6) {
                  HStack(spacing: 8) {
                    Text("#\(item.id + 1)")
                      .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                      .foregroundStyle(.teal)
                    Text(item.fullMatch.isEmpty ? L10n.tr("(Empty match)") : item.fullMatch)
                      .font(.system(size: 12, design: .monospaced))
                      .foregroundStyle(.primary)
                      .textSelection(.enabled)
                    Spacer()
                    Text("@\(item.range.location)")
                      .font(.system(size: 10.5, design: .monospaced))
                      .foregroundStyle(.tertiary)
                  }
                  if !item.groups.isEmpty {
                    FlowLayout(spacing: 6, rowSpacing: 6) {
                      ForEach(Array(item.groups.enumerated()), id: \.offset) { gIdx, gVal in
                        HStack(spacing: 4) {
                          Text("$\(gIdx + 1)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(.indigo)
                          Text(gVal.isEmpty ? "∅" : gVal)
                            .font(.system(size: 11, design: .monospaced))
                        }
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Color.indigo.opacity(0.1), in: Capsule())
                      }
                    }
                  }
                }
                .padding(10)
                .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
              }
            }
          }
        }
        .padding(14)
      }
    }
  }
}

struct FindReplaceLivePreviewView: View {
  let text: String
  let search: String
  let replacement: String
  let isRegex: Bool
  let flags: String
  let fontSize: CGFloat
  let onCopied: () -> Void
  @State private var copied = false

  private var previewResult: Result<(replaced: String, count: Int), Error> {
    guard !search.isEmpty else { return .success((text, 0)) }
    if isRegex {
      var opts: NSRegularExpression.Options = []
      if flags.contains("i") { opts.insert(.caseInsensitive) }
      if flags.contains("m") { opts.insert(.anchorsMatchLines) }
      do {
        let regex = try NSRegularExpression(pattern: search, options: opts)
        let nsRange = NSRange(location: 0, length: (text as NSString).length)
        let count: Int
        let out: String
        if flags.contains("g") {
          count = regex.numberOfMatches(in: text, range: nsRange)
          out = regex.stringByReplacingMatches(in: text, options: [], range: nsRange, withTemplate: replacement)
        } else if let first = regex.firstMatch(in: text, range: nsRange) {
          count = 1
          let rep = regex.replacementString(for: first, in: text, offset: 0, template: replacement)
          out = (text as NSString).replacingCharacters(in: first.range, with: rep)
        } else {
          count = 0
          out = text
        }
        return .success((out, count))
      } catch {
        return .failure(error)
      }
    } else {
      let parts = text.components(separatedBy: search)
      return .success((parts.joined(separator: replacement), max(0, parts.count - 1)))
    }
  }

  var body: some View {
    switch previewResult {
    case .failure(let error):
      VStack(spacing: 0) {
        ResultReportView(report: ResultReport("failure", L10n.tr("Invalid Regular Expression"), error.localizedDescription))
        Spacer()
      }
    case .success(let outcome):
      VStack(alignment: .leading, spacing: 12) {
        HStack(spacing: 8) {
          StudioAnimatedBadge(
            title: L10n.tr("Matches"),
            value: "\(outcome.count)",
            symbol: "arrow.2.squarepath",
            tint: outcome.count > 0 ? .teal : .secondary
          )
          Spacer()
          Button {
            guard Clipboard.copy(outcome.replaced) else { return }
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
        }
        .padding(.horizontal, 14).padding(.top, 12)

        ScrollView {
          Text(outcome.replaced)
            .font(.system(size: fontSize, design: .monospaced))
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

// MARK: - Text Stats Bento Dashboard

struct TextStatsDashboardView: View {
  let rows: [ResultRow]
  var sourceText: String? = nil
  let isCurrent: Bool
  let onCopied: () -> Void
  @State private var copiedIndex: Int?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var metricSymbols: [String] {
    ["character.cursor.ibeam", "textformat.abc", "number.square", "doc.text", "list.bullet", "text.word.spacing"]
  }

  private var readingTimeLabel: String? {
    guard let sourceText, !sourceText.isEmpty else { return nil }
    let words = sourceText.split { $0.isWhitespace || $0.isNewline }.count
    let mins = max(1, Int((Double(max(words, sourceText.count / 4)) / 220.0).rounded(.up)))
    return L10n.tr("~\(mins) min read")
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        compositionBar
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 10)], spacing: 10) {
          ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
            let copied = copiedIndex == index
            Button {
              guard isCurrent, Clipboard.copy(row.value) else { return }
              onCopied()
              copiedIndex = index
              Task {
                try? await Task.sleep(for: .seconds(1.2))
                if copiedIndex == index { copiedIndex = nil }
              }
            } label: {
              VStack(alignment: .leading, spacing: 8) {
                HStack {
                  Image(systemName: metricSymbols.indices.contains(index) ? metricSymbols[index] : "number")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.teal)
                  Spacer()
                  Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 10.5))
                    .foregroundStyle(copied ? Color.green : Color.secondary.opacity(0.6))
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: copied)
                }
                Text(row.value)
                  .font(.system(size: 26, weight: .semibold, design: .rounded))
                  .monospacedDigit()
                  .contentTransition(.numericText())
                  .foregroundStyle(.primary)
                  .lineLimit(1)
                  .minimumScaleFactor(0.6)
                Text(row.label)
                  .font(.system(size: 11.5))
                  .foregroundStyle(.secondary)
                  .lineLimit(2)
              }
              .padding(14)
              .frame(maxWidth: .infinity, alignment: .leading)
              .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
              .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                  .strokeBorder(copied ? Color.green.opacity(0.45) : .primary.opacity(0.08), lineWidth: 0.75)
              }
            }
            .buttonStyle(TactileCardButtonStyle(cornerRadius: 10))
            .disabled(!isCurrent)
            .help(L10n.tr("Copy ") + row.label)
          }
        }
      }
      .padding(16)
    }
  }

  @ViewBuilder private var compositionBar: some View {
    if let sourceText, !sourceText.isEmpty, sourceText.utf8.count <= 65_536 {
      let counts: (letters: Int, digits: Int, spaces: Int, other: Int, total: Int) = {
        var l = 0, d = 0, s = 0, o = 0, t = 0
        for scalar in sourceText.unicodeScalars {
          t += 1
          if CharacterSet.letters.contains(scalar) { l += 1 }
          else if CharacterSet.decimalDigits.contains(scalar) { d += 1 }
          else if CharacterSet.whitespacesAndNewlines.contains(scalar) { s += 1 }
          else { o += 1 }
        }
        return (l, d, s, o, max(1, t))
      }()
      let letters = counts.letters
      let digits = counts.digits
      let spaces = counts.spaces
      let other = counts.other
      let total = counts.total

      StudioHeroCard {
        HStack {
          Text(L10n.tr("Character Composition"))
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(.secondary)
          Spacer()
          if let readingTimeLabel {
            StudioAnimatedBadge(title: readingTimeLabel, symbol: "book.closed", tint: .teal)
          }
        }
        GeometryReader { geo in
          HStack(spacing: 2) {
            if letters > 0 { Capsule().fill(Color.teal).frame(width: max(4, geo.size.width * CGFloat(letters) / CGFloat(total))) }
            if digits > 0 { Capsule().fill(Color.blue).frame(width: max(4, geo.size.width * CGFloat(digits) / CGFloat(total))) }
            if spaces > 0 { Capsule().fill(Color.secondary.opacity(0.35)).frame(width: max(4, geo.size.width * CGFloat(spaces) / CGFloat(total))) }
            if other > 0 { Capsule().fill(Color.orange).frame(width: max(4, geo.size.width * CGFloat(other) / CGFloat(total))) }
          }
          .animation(StudioMotion.spring(reduceMotion), value: total)
        }
        .frame(height: 7)
        HStack(spacing: 12) {
          legendDot(L10n.tr("Letters"), count: letters, tint: .teal)
          legendDot(L10n.tr("Digits"), count: digits, tint: .blue)
          legendDot(L10n.tr("Whitespace"), count: spaces, tint: .secondary)
          legendDot(L10n.tr("Symbols"), count: other, tint: .orange)
        }
        .font(.system(size: 10.5))
      }
    }
  }

  private func legendDot(_ title: String, count: Int, tint: Color) -> some View {
    HStack(spacing: 4) {
      Circle().fill(tint).frame(width: 6, height: 6)
      Text(title).foregroundStyle(.secondary)
      Text("\(count)").fontWeight(.medium).monospacedDigit()
    }
  }
}

// MARK: - Text Diff Bar

struct TextDiffToolbar<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>

  private var wsField: OptionField<T.Options>? { T.fields.first { $0.id == "ignoreWhitespace" } }

  private var diffSummary: (added: Int, removed: Int)? {
    guard session.current, let text = session.output?.text, !text.isEmpty else { return nil }
    let lines = text.components(separatedBy: "\n")
    let added = lines.filter { $0.hasPrefix("+ ") }.count
    let removed = lines.filter { $0.hasPrefix("− ") }.count
    return (added, removed)
  }

  var body: some View {
    HStack(spacing: 12) {
      if let wsField {
        Toggle(wsField.label, isOn: Binding(
          get: { wsField.read(session.options) == "true" },
          set: { wsField.write(&session.options, String($0)) }
        ))
        .toggleStyle(.switch)
        .controlSize(.small)
        .font(.system(size: 12, weight: .medium))
      }
      Spacer()
      if let summary = diffSummary {
        HStack(spacing: 8) {
          Text("+\(summary.added)")
            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(.green)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(.green.opacity(0.12), in: Capsule())
          Text("−\(summary.removed)")
            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(.red)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(.red.opacity(0.12), in: Capsule())
        }
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 8)
    .flushWorkbenchRibbon()
  }
}
