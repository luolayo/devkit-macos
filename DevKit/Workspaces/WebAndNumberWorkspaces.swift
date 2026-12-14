import DevKitCore
import SwiftUI

// MARK: - HTTP Status Reference Browser

private let httpStatusDirectory: [(code: Int, phrase: String)] = [
  (100, "Continue"), (101, "Switching Protocols"),
  (200, "OK"), (201, "Created"), (202, "Accepted"), (204, "No Content"),
  (301, "Moved Permanently"), (302, "Found"), (304, "Not Modified"), (307, "Temporary Redirect"), (308, "Permanent Redirect"),
  (400, "Bad Request"), (401, "Unauthorized"), (403, "Forbidden"), (404, "Not Found"), (405, "Method Not Allowed"),
  (408, "Request Timeout"), (409, "Conflict"), (410, "Gone"), (413, "Content Too Large"), (415, "Unsupported Media Type"),
  (418, "I'm a Teapot"), (422, "Unprocessable Content"), (429, "Too Many Requests"),
  (500, "Internal Server Error"), (502, "Bad Gateway"), (503, "Service Unavailable"), (504, "Gateway Timeout"),
]

struct HttpStatusBrowserPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @State private var selectedGroup = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var filteredCodes: [(code: Int, phrase: String)] {
    let query = session.input.text.trimmingCharacters(in: .whitespacesAndNewlines)
    return httpStatusDirectory.filter { item in
      let matchesGroup = selectedGroup == 0 || item.code / 100 == selectedGroup
      let matchesQuery = query.isEmpty || String(item.code).contains(query) || item.phrase.localizedCaseInsensitiveContains(query)
      return matchesGroup && matchesQuery
    }
  }

  private func tint(for code: Int) -> Color {
    switch code / 100 {
    case 1: .secondary
    case 2: .green
    case 3: .blue
    case 4: .orange
    case 5: .red
    default: .secondary
    }
  }

  var body: some View {
    VStack(spacing: 0) {
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 8) {
          Image(systemName: "magnifyingglass")
            .font(.system(size: 13))
            .foregroundStyle(.secondary)
          TextField(session.presentation.placeholder, text: $session.input.text)
            .textFieldStyle(.plain)
            .font(.system(size: 15, weight: .medium, design: .monospaced))
            .onSubmit { session.run() }
            .accessibilityLabel(session.presentation.inputTitle)
          if !session.input.text.isEmpty {
            Button { session.input.text = "" } label: {
              Image(systemName: "xmark.circle.fill").font(.system(size: 12)).foregroundStyle(.tertiary)
            }.buttonStyle(.plain)
          }
        }
        .padding(.horizontal, 11).padding(.vertical, 8)
        .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 9, style: .continuous)
            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
        }

        SlidingPillBar(
          options: [
            SlidingPillOption(id: 0, title: L10n.tr("All"), tint: .blue),
            SlidingPillOption(id: 1, title: "1xx", tint: .secondary),
            SlidingPillOption(id: 2, title: "2xx", tint: .green),
            SlidingPillOption(id: 3, title: "3xx", tint: .blue),
            SlidingPillOption(id: 4, title: "4xx", tint: .orange),
            SlidingPillOption(id: 5, title: "5xx", tint: .red),
          ],
          selection: $selectedGroup,
          scrollable: true,
          compact: true
        )
      }
      .padding(14)
      .background(Color(nsColor: .workspaceRibbon))
      .overlay(alignment: .bottom) { Divider().opacity(0.6) }

      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(filteredCodes, id: \.code) { item in
            let active = session.input.text.trimmingCharacters(in: .whitespacesAndNewlines) == String(item.code)
            let color = tint(for: item.code)
            Button {
              session.input.text = String(item.code)
              session.run()
            } label: {
              HStack(spacing: 12) {
                Text(String(item.code))
                  .font(.system(size: 12, weight: .bold, design: .monospaced))
                  .foregroundStyle(color)
                  .frame(width: 44, alignment: .center)
                  .padding(.vertical, 3)
                  .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                Text(item.phrase)
                  .font(.system(size: 12.5, weight: active ? .semibold : .regular))
                  .foregroundStyle(.primary)
                Spacer()
              }
              .padding(.horizontal, 14).padding(.vertical, 7)
              .background(active ? Color.accentColor.opacity(0.11) : .clear)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Divider().opacity(0.35)
          }
        }
        .animation(StudioMotion.snappy(reduceMotion), value: selectedGroup)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}

struct HttpStatusResultView: View {
  let rows: [ResultRow]
  let fontSize: CGFloat
  let isCurrent: Bool
  let onCopied: () -> Void

  var body: some View {
    let codeText = rows.first { $0.label == L10n.tr("Status Code") }?.value ?? ""
    let phraseText = rows.first { $0.label == L10n.tr("Status") }?.value ?? ""
    let groupText = rows.first { $0.label == L10n.tr("Category") }?.value ?? ""
    let code = Int(codeText) ?? 0
    let tint: Color = (200..<300).contains(code) ? .green : (300..<400).contains(code) ? .blue : (400..<500).contains(code) ? .orange : code >= 500 ? .red : .secondary

    VStack(spacing: 0) {
      if !codeText.isEmpty {
        HStack(spacing: 14) {
          Text(codeText)
            .font(.system(size: 28, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(tint)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
          VStack(alignment: .leading, spacing: 4) {
            Text(phraseText)
              .font(.system(size: 16, weight: .semibold))
            Text(groupText)
              .font(.system(size: 11.5, weight: .medium))
              .foregroundStyle(tint)
          }
          Spacer()
        }
        .padding(14)
        .background(Color(nsColor: .workspaceSubtleSurface))
        .overlay(alignment: .bottom) { Divider().opacity(0.55) }
      }

      ResultKeyValueTable(rows: rows, report: nil, toolID: "http-status", fontSize: fontSize, isCurrent: isCurrent, onCopied: onCopied)
    }
  }
}

// MARK: - MIME Types Browser

private let mimeCategories: [(id: String, items: [String])] = [
  ("web", ["json", "html", "css", "js", "ts", "wasm", "xml", "woff2"]),
  ("images", ["png", "jpg", "webp", "svg", "gif", "heic", "ico", "avif"]),
  ("docs", ["pdf", "txt", "md", "csv", "rtf"]),
  ("media", ["mp4", "webm", "mp3", "wav", "zip", "gz"]),
]

struct MimeTypesBrowserPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @State private var group = "web"

  private func groupTitle(_ id: String) -> String {
    switch id {
    case "web": "Web"
    case "images": L10n.tr("Images")
    case "docs": L10n.tr("Documents")
    default: L10n.tr("Media")
    }
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        WorkbenchSection(title: session.presentation.inputTitle) {
          StudioHeroInputField(
            placeholder: session.presentation.placeholder,
            text: $session.input.text,
            fontSize: 24,
            accent: .cyan,
            onSubmit: session.run
          )
        }

        WorkbenchSection(title: L10n.tr("Common File Types")) {
          SlidingPillBar(
            options: mimeCategories.map { item in
              SlidingPillOption(id: item.id, title: groupTitle(item.id), tint: .cyan)
            },
            selection: $group,
            scrollable: true,
            compact: true
          )

          let extensions = mimeCategories.first { $0.id == group }?.items ?? []
          PresetChipBar(items: extensions.map { ext in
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
      }
      .padding(18)
    }
  }
}

// MARK: - URL Parser Studio

struct UrlParserStudioPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>

  private var liveComponents: URLComponents? {
    let trimmed = session.input.text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    return URLComponents(string: trimmed)
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        WorkbenchSection(title: session.presentation.inputTitle) {
          HStack(spacing: 8) {
            Image(systemName: liveComponents?.scheme == "https" || liveComponents?.scheme == "wss" ? "lock.fill" : "globe")
              .font(.system(size: 12.5))
              .foregroundStyle(liveComponents?.scheme == "https" || liveComponents?.scheme == "wss" ? Color.green : .cyan)
            TextField(session.presentation.placeholder, text: $session.input.text)
              .textFieldStyle(.plain)
              .font(.system(size: 14, weight: .medium, design: .monospaced))
              .onSubmit { session.run() }
              .accessibilityLabel(session.presentation.inputTitle)
            if !session.input.text.isEmpty {
              Button { session.input.text = "" } label: {
                Image(systemName: "xmark.circle.fill").font(.system(size: 12)).foregroundStyle(.tertiary)
              }.buttonStyle(.plain)
            }
          }
          .padding(.horizontal, 12).padding(.vertical, 9)
          .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
          .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .strokeBorder(.primary.opacity(0.09), lineWidth: 0.75)
          }

          PresetChipBar(items: [
            PresetChipItem(id: "u1", title: "HTTPS + Query", monospaced: false) {
              session.input.text = "https://api.example.com:8443/v2/users?role=admin&active=true#profile"
            },
            PresetChipItem(id: "u2", title: "WebSocket", monospaced: false) {
              session.input.text = "wss://stream.example.com/ws?token=abc"
            },
            PresetChipItem(id: "u3", title: "IPv6", monospaced: false) {
              session.input.text = "http://[2001:db8::1]:8080/health"
            },
          ])
        }

        if let c = liveComponents {
          WorkbenchSection(title: L10n.tr("URL Structure")) {
            VStack(spacing: 8) {
              anatomyRow("Scheme", value: c.scheme, tint: .cyan)
              anatomyRow("Host", value: c.host, tint: .blue)
              anatomyRow("Port", value: c.port.map(String.init), tint: .purple)
              anatomyRow("Path", value: c.path.isEmpty ? nil : c.path, tint: .teal)
              anatomyRow("Query", value: c.percentEncodedQuery, tint: .orange)
              anatomyRow("Fragment", value: c.fragment, tint: .pink)
            }
          }
        }
      }
      .padding(18)
    }
  }

  @ViewBuilder private func anatomyRow(_ label: String, value: String?, tint: Color) -> some View {
    if let value, !value.isEmpty {
      HStack(alignment: .top, spacing: 10) {
        Text(label)
          .font(.system(size: 11, weight: .semibold, design: .monospaced))
          .foregroundStyle(tint)
          .padding(.horizontal, 7).padding(.vertical, 2)
          .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
          .frame(width: 78, alignment: .leading)
        Text(value)
          .font(.system(size: 12, design: .monospaced))
          .textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }
}

// MARK: - Number Base Studio

struct NumberBaseStudioPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var swapAngle: Double = 0

  private var fromField: OptionField<T.Options>? { T.fields.first { $0.id == "from" } }
  private var toField: OptionField<T.Options>? { T.fields.first { $0.id == "to" } }
  private var fromBinding: Binding<String> {
    Binding(get: { fromField?.read(session.options) ?? "10" }, set: { fromField?.write(&session.options, $0) })
  }
  private var toBinding: Binding<String> {
    Binding(get: { toField?.read(session.options) ?? "16" }, set: { toField?.write(&session.options, $0) })
  }

  private var baseDescriptions: [(id: String, short: String, radix: String)] {
    [
      ("2", "BIN", L10n.tr("Base 2")),
      ("8", "OCT", L10n.tr("Base 8")),
      ("10", "DEC", L10n.tr("Base 10")),
      ("16", "HEX", L10n.tr("Base 16")),
    ]
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        WorkbenchSection(title: session.presentation.inputTitle) {
          StudioHeroInputField(
            placeholder: session.presentation.placeholder,
            text: $session.input.text,
            fontSize: 28,
            accent: .green,
            onSubmit: session.run
          ) {
            let short = baseDescriptions.first { $0.id == fromBinding.wrappedValue }?.short ?? "DEC"
            Text(short)
              .font(.system(size: 11.5, weight: .bold, design: .monospaced))
              .foregroundStyle(.green)
              .padding(.horizontal, 8).padding(.vertical, 4)
              .background(Color.green.opacity(0.12), in: Capsule())
          }

          PresetChipBar(items: [
            ("255", "10"), ("4096", "10"), ("FF", "16"), ("10101010", "2"),
          ].map { sample, base in
            PresetChipItem(id: "nb-\(sample)", title: sample, monospaced: true) {
              fromBinding.wrappedValue = base
              session.input.text = sample
              session.run()
            }
          })
        }

        WorkbenchSection(title: L10n.tr("Conversion Units")) {
          VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
              Text(fromField?.label ?? L10n.tr("Source Base"))
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
              SlidingPillBar(
                options: baseDescriptions.map {
                  SlidingPillOption(id: $0.id, title: "\($0.short) (\($0.id))", tint: .green)
                },
                selection: fromBinding,
                scrollable: true,
                compact: true
              )
            }

            HStack(spacing: 8) {
              Text(toField?.label ?? L10n.tr("Target Base"))
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
              SlidingPillBar(
                options: baseDescriptions.map {
                  SlidingPillOption(id: $0.id, title: "\($0.short) (\($0.id))", tint: .green)
                },
                selection: toBinding,
                scrollable: true,
                compact: true
              )
              Button {
                withAnimation(StudioMotion.bouncy(reduceMotion)) {
                  swapAngle += 180
                  let a = fromBinding.wrappedValue
                  let b = toBinding.wrappedValue
                  fromBinding.wrappedValue = b
                  toBinding.wrappedValue = a
                }
              } label: {
                Image(systemName: "arrow.up.arrow.down")
                  .font(.system(size: 11, weight: .semibold))
                  .rotationEffect(.degrees(swapAngle))
              }
              .buttonStyle(PaneHeaderButtonStyle(highlighted: true))
              .help(L10n.tr("Swap Bases"))
            }
          }
        }
      }
      .padding(18)
    }
  }
}

// MARK: - Unit Conversion Studio

private let unitCategoryGroups: [(id: String, units: [String])] = [
  ("data", ["B", "KB", "MB", "GB", "KiB", "MiB", "GiB"]),
  ("duration", ["ms", "s", "min", "h"]),
  ("rate", ["bit/s", "Kbit/s", "Mbit/s", "MB/s"]),
]

struct UnitConvertStudioPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var swapAngle: Double = 0

  private var fromField: OptionField<T.Options>? { session.visibleFields.first { $0.id == "from" } }
  private var toField: OptionField<T.Options>? { session.visibleFields.first { $0.id == "to" } }
  private var fromValue: String { fromField?.read(session.options) ?? "KiB" }
  private var toValue: String { toField?.read(session.options) ?? "B" }

  private var activeGroup: String {
    unitCategoryGroups.first { $0.units.contains(fromValue) }?.id ?? "data"
  }

  private func groupTitle(_ id: String) -> String {
    switch id {
    case "data": L10n.tr("Data Size")
    case "duration": L10n.tr("Duration")
    default: L10n.tr("Data Rate")
    }
  }

  var body: some View {
    let units = unitCategoryGroups.first { $0.id == activeGroup }?.units ?? []
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        SlidingPillBar(
          options: unitCategoryGroups.map { item in
            SlidingPillOption(id: item.id, title: groupTitle(item.id), tint: .green)
          },
          selection: Binding(
            get: { activeGroup },
            set: { next in
              guard let group = unitCategoryGroups.first(where: { $0.id == next }),
                let first = group.units.first else { return }
              fromField?.write(&session.options, first)
              if group.units.count > 1 { toField?.write(&session.options, group.units[1]) }
            }
          ),
          compact: true
        )

        WorkbenchSection(title: session.presentation.inputTitle) {
          StudioHeroInputField(
            placeholder: session.presentation.placeholder,
            text: $session.input.text,
            fontSize: 28,
            accent: .green,
            onSubmit: session.run
          ) {
            Text(fromValue)
              .font(.system(size: 13, weight: .bold, design: .monospaced))
              .foregroundStyle(.green)
              .padding(.horizontal, 8).padding(.vertical, 4)
              .background(Color.green.opacity(0.12), in: Capsule())
          }
        }

        WorkbenchSection(title: L10n.tr("Conversion Units")) {
          VStack(alignment: .leading, spacing: 6) {
            Text(fromField?.label ?? L10n.tr("Source Unit")).font(.system(size: 11.5)).foregroundStyle(.secondary)
            PresetChipBar(items: units.map { unit in
              PresetChipItem(id: "from-\(unit)", title: unit, monospaced: true, active: fromValue == unit) {
                fromField?.write(&session.options, unit)
              }
            })
          }

          HStack {
            Text(toField?.label ?? L10n.tr("Target Unit")).font(.system(size: 11.5)).foregroundStyle(.secondary)
            Spacer()
            Button {
              withAnimation(StudioMotion.bouncy(reduceMotion)) {
                swapAngle += 180
                let a = fromValue
                let b = toValue
                fromField?.write(&session.options, b)
                toField?.write(&session.options, a)
              }
            } label: {
              HStack(spacing: 4) {
                Image(systemName: "arrow.up.arrow.down")
                  .rotationEffect(.degrees(swapAngle))
                Text(L10n.tr("Swap Units"))
              }
            }
            .buttonStyle(PaneHeaderButtonStyle(highlighted: true))
          }

          PresetChipBar(items: units.map { unit in
            PresetChipItem(id: "to-\(unit)", title: unit, monospaced: true, active: toValue == unit) {
              toField?.write(&session.options, unit)
            }
          })
        }
      }
      .padding(18)
    }
  }
}

// MARK: - CSS Unit Studio

struct CssUnitStudioPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var swapAngle: Double = 0

  private var fromField: OptionField<T.Options>? { T.fields.first { $0.id == "from" } }
  private var toField: OptionField<T.Options>? { T.fields.first { $0.id == "to" } }
  private var extraFields: [OptionField<T.Options>] {
    session.visibleFields.filter { !["from", "to"].contains($0.id) }
  }

  private var cssUnits: [String] { ["px", "rem", "em", "vw", "vh"] }

  var body: some View {
    let fromVal = fromField?.read(session.options) ?? "px"
    let toVal = toField?.read(session.options) ?? "rem"

    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        WorkbenchSection(title: session.presentation.inputTitle) {
          StudioHeroInputField(
            placeholder: session.presentation.placeholder,
            text: $session.input.text,
            fontSize: 28,
            accent: .purple,
            onSubmit: session.run
          ) {
            Text(fromVal)
              .font(.system(size: 13, weight: .bold, design: .monospaced))
              .foregroundStyle(.purple)
              .padding(.horizontal, 8).padding(.vertical, 4)
              .background(Color.purple.opacity(0.12), in: Capsule())
          }
        }

        WorkbenchSection(title: L10n.tr("Conversion Units")) {
          VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
              Text(fromField?.label ?? L10n.tr("Source Unit"))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
              SlidingPillBar(
                options: cssUnits.map { SlidingPillOption(id: $0, title: $0, tint: .purple) },
                selection: Binding(get: { fromVal }, set: { fromField?.write(&session.options, $0) }),
                compact: true
              )
            }

            HStack(spacing: 8) {
              Text(toField?.label ?? L10n.tr("Target Unit"))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
              SlidingPillBar(
                options: cssUnits.map { SlidingPillOption(id: $0, title: $0, tint: .purple) },
                selection: Binding(get: { toVal }, set: { toField?.write(&session.options, $0) }),
                compact: true
              )
              Button {
                withAnimation(StudioMotion.bouncy(reduceMotion)) {
                  swapAngle += 180
                  fromField?.write(&session.options, toVal)
                  toField?.write(&session.options, fromVal)
                }
              } label: {
                Image(systemName: "arrow.up.arrow.down")
                  .font(.system(size: 11, weight: .semibold))
                  .rotationEffect(.degrees(swapAngle))
              }
              .buttonStyle(PaneHeaderButtonStyle(highlighted: true))
              .help(L10n.tr("Swap Units"))
            }
          }
        }

        if !extraFields.isEmpty {
          WorkbenchSection(title: L10n.tr("Base Dimensions")) {
            if let wField = extraFields.first(where: { $0.id == "width" }),
              let hField = extraFields.first(where: { $0.id == "height" }) {
              PresetChipBar(items: [
                ("Desktop · 1440×900", 1440, 900),
                ("HD · 1920×1080", 1920, 1080),
                ("Mobile · 390×844", 390, 844),
              ].map { title, w, h in
                let active = wField.read(session.options) == String(w) && hField.read(session.options) == String(h)
                return PresetChipItem(id: title, title: title, monospaced: true, active: active) {
                  wField.write(&session.options, String(w))
                  hField.write(&session.options, String(h))
                }
              })
            }
            ToolParameterFields(options: $session.options, fields: extraFields)
          }
        }
      }
      .padding(18)
    }
  }
}

// MARK: - Number Format Studio

struct NumberFormatStudioPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>

  private var scaleField: OptionField<T.Options>? { T.fields.first { $0.id == "scale" } }
  private var roundingField: OptionField<T.Options>? { T.fields.first { $0.id == "rounding" } }
  private var groupingField: OptionField<T.Options>? { T.fields.first { $0.id == "grouping" } }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        WorkbenchSection(title: session.presentation.inputTitle) {
          StudioHeroInputField(
            placeholder: session.presentation.placeholder,
            text: $session.input.text,
            fontSize: 28,
            accent: .green,
            onSubmit: session.run
          )
        }

        if let scaleField, case .integer(let range) = scaleField.kind {
          let scaleBinding = Binding(
            get: { Int(scaleField.read(session.options)) ?? 2 },
            set: { scaleField.write(&session.options, String($0)) }
          )
          WorkbenchSection(title: scaleField.label) {
            HStack(spacing: 10) {
              PresetChipBar(items: [0, 2, 4, 6].map { val in
                PresetChipItem(id: "scale-\(val)", title: "\(val)", monospaced: true, tint: .green, active: scaleBinding.wrappedValue == val) {
                  scaleBinding.wrappedValue = val
                }
              })
              Spacer()
              Stepper(value: scaleBinding, in: range) {
                Text("\(scaleBinding.wrappedValue)")
                  .font(.system(size: 12, weight: .semibold, design: .monospaced))
                  .monospacedDigit()
              }
              .fixedSize()
            }
          }
        }

        if let roundingField, case .choice(let modes) = roundingField.kind {
          let roundingBinding = Binding(
            get: { roundingField.read(session.options) },
            set: { roundingField.write(&session.options, $0) }
          )
          WorkbenchSection(title: roundingField.label) {
            SlidingPillBar(
              options: modes.map {
                SlidingPillOption(id: $0, title: ToolOptionLabels.title($0), tint: .green)
              },
              selection: roundingBinding,
              scrollable: true,
              compact: true
            )
          }
        }

        if let groupingField {
          Toggle(
            groupingField.label,
            isOn: Binding(
              get: { groupingField.read(session.options) == "true" },
              set: { groupingField.write(&session.options, String($0)) }
            )
          )
          .toggleStyle(.switch)
          .controlSize(.small)
          .font(.system(size: 12.5, weight: .medium))
        }
      }
      .padding(18)
    }
  }
}

// MARK: - DNS Lookup Studio

struct DnsStudioPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @State private var showResolver = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var recordField: OptionField<T.Options>? { T.fields.first { $0.id == "record" } }
  private var resolverFields: [OptionField<T.Options>] {
    session.visibleFields.filter { ["resolver", "port"].contains($0.id) }
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        WorkbenchSection(title: session.presentation.inputTitle) {
          HStack(spacing: 8) {
            Image(systemName: "globe")
              .font(.system(size: 13))
              .foregroundStyle(.cyan)
            TextField(session.presentation.placeholder, text: $session.input.text)
              .textFieldStyle(.plain)
              .font(.system(size: 16, weight: .medium, design: .monospaced))
              .onSubmit { session.run() }
              .accessibilityLabel(session.presentation.inputTitle)
            if !session.input.text.isEmpty {
              Button { session.input.text = "" } label: {
                Image(systemName: "xmark.circle.fill").font(.system(size: 12)).foregroundStyle(.tertiary)
              }.buttonStyle(.plain)
            }
          }
          .padding(.horizontal, 12).padding(.vertical, 9)
          .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
          .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .strokeBorder(.primary.opacity(0.09), lineWidth: 0.75)
          }

          PresetChipBar(items: ["example.com", "apple.com", "github.com"].map { domain in
            PresetChipItem(
              id: "dns-dom-\(domain)",
              title: domain,
              monospaced: true,
              active: session.input.text.trimmingCharacters(in: .whitespacesAndNewlines) == domain
            ) {
              session.input.text = domain
            }
          })
        }

        if let recordField, case .choice(let choices) = recordField.kind {
          let recordBinding = Binding(
            get: { recordField.read(session.options) },
            set: { recordField.write(&session.options, $0) }
          )
          WorkbenchSection(title: recordField.label) {
            PresetChipBar(items: choices.map { record in
              PresetChipItem(
                id: "dns-rec-\(record)",
                title: record,
                monospaced: true,
                tint: .cyan,
                active: recordBinding.wrappedValue == record
              ) { recordBinding.wrappedValue = record }
            })
          }
        }

        if !resolverFields.isEmpty {
          VStack(alignment: .leading, spacing: 10) {
            Button {
              withAnimation(StudioMotion.snappy(reduceMotion)) {
                showResolver.toggle()
              }
            } label: {
              HStack(spacing: 6) {
                Image(systemName: "chevron.right")
                  .font(.system(size: 9.5, weight: .semibold))
                  .rotationEffect(.degrees(showResolver ? 90 : 0))
                Text(L10n.tr("Resolver"))
                  .font(.system(size: 11.5, weight: .semibold))
                Spacer()
              }
              .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)

            if showResolver {
              ToolParameterFields(options: $session.options, fields: resolverFields)
            }
          }
        }
      }
      .padding(18)
    }
  }
}

/// Simultaneous BIN / OCT / DEC / HEX live conversion cards for 64-bit integers.
struct NumberBaseLiveCardsView: View {
  let text: String
  let fromBase: Int
  let onCopied: () -> Void
  @State private var copiedBase: Int?

  private var parsedValue: Int64? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    return Int64(trimmed, radix: fromBase)
  }

  private func groupedBinary(_ raw: String) -> String {
    let paddedCount = ((raw.count + 3) / 4) * 4
    let padded = String(repeating: "0", count: max(0, paddedCount - raw.count)) + raw
    var out = ""
    for (idx, ch) in padded.enumerated() {
      if idx > 0 && idx % 4 == 0 { out.append(" ") }
      out.append(ch)
    }
    return out
  }

  var body: some View {
    if let number = parsedValue {
      let binaryRaw = String(number, radix: 2)
      let bases: [(radix: Int, short: String, title: String, displayValue: String, copyValue: String, tint: Color)] = [
        (2, "BIN", L10n.tr("Base 2"), groupedBinary(binaryRaw), binaryRaw, .green),
        (8, "OCT", L10n.tr("Base 8"), String(number, radix: 8), String(number, radix: 8), .teal),
        (10, "DEC", L10n.tr("Base 10"), String(number, radix: 10), String(number, radix: 10), .blue),
        (16, "HEX", L10n.tr("Base 16"), "0x" + String(number, radix: 16).uppercased(), String(number, radix: 16).uppercased(), .purple),
      ]
      ScrollView {
        VStack(alignment: .leading, spacing: 10) {
          ForEach(bases, id: \.radix) { item in
            let copied = copiedBase == item.radix
            Button {
              if Clipboard.copy(item.copyValue) {
                onCopied()
                copiedBase = item.radix
                Task {
                  try? await Task.sleep(for: .seconds(1.2))
                  if copiedBase == item.radix { copiedBase = nil }
                }
              }
            } label: {
              HStack(spacing: 12) {
                Text(item.short)
                  .font(.system(size: 11, weight: .bold, design: .monospaced))
                  .foregroundStyle(item.tint)
                  .frame(width: 40)
                  .padding(.vertical, 4)
                  .background(item.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                  Text(item.displayValue)
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                  Text(item.title)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                  .font(.system(size: 11))
                  .foregroundStyle(copied ? Color.green : .secondary)
                  .contentTransition(.symbolEffect(.replace))
                  .symbolEffect(.bounce, value: copied)
              }
              .padding(12)
              .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
              .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                  .strokeBorder(copied ? Color.green.opacity(0.45) : .primary.opacity(0.08), lineWidth: 0.75)
              }
            }
            .buttonStyle(TactileCardButtonStyle(cornerRadius: 10))
          }
        }
        .padding(16)
      }
    }
  }
}

struct UrlLiveResultView: View {
  let urlString: String
  let onCopied: () -> Void
  @State private var copiedKey: String?

  private var components: URLComponents? {
    let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    return URLComponents(string: trimmed)
  }

  var body: some View {
    if let c = components {
      let baseRows: [(String, String, Color)] = [
        ("Scheme", c.scheme ?? "", .cyan),
        ("Host", c.host ?? "", .blue),
        ("Port", c.port.map(String.init) ?? "", .purple),
        ("Path", c.path, .teal),
        ("Fragment", c.fragment ?? "", .pink),
      ].filter { !$0.1.isEmpty }
      let queryItems = c.queryItems ?? []

      ScrollView {
        VStack(alignment: .leading, spacing: 12) {
          ForEach(baseRows, id: \.0) { label, value, tint in
            copyCard(id: "url-\(label)", badge: label, value: value, tint: tint)
          }

          if !queryItems.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
              Text(L10n.tr("Query Parameters"))
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
              ForEach(Array(queryItems.enumerated()), id: \.offset) { idx, item in
                copyCard(id: "qp-\(idx)", badge: item.name, value: item.value ?? "", tint: .orange)
              }
            }
            .padding(.top, 4)
          }
        }
        .padding(14)
      }
    }
  }

  private func copyCard(id: String, badge: String, value: String, tint: Color) -> some View {
    let copied = copiedKey == id
    return Button {
      guard Clipboard.copy(value) else { return }
      onCopied()
      copiedKey = id
      Task {
        try? await Task.sleep(for: .seconds(1.2))
        if copiedKey == id { copiedKey = nil }
      }
    } label: {
      HStack(spacing: 10) {
        Text(badge)
          .font(.system(size: 11, weight: .bold, design: .monospaced))
          .foregroundStyle(tint)
          .padding(.horizontal, 8).padding(.vertical, 3)
          .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        Text(value.isEmpty ? L10n.tr("(Empty value)") : value)
          .font(.system(size: 12.5, design: .monospaced))
          .foregroundStyle(value.isEmpty ? .tertiary : .primary)
          .textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading)
        Image(systemName: copied ? "checkmark" : "doc.on.doc")
          .font(.system(size: 11))
          .foregroundStyle(copied ? .green : .secondary)
          .contentTransition(.symbolEffect(.replace))
          .symbolEffect(.bounce, value: copied)
      }
      .padding(11)
      .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .strokeBorder(copied ? Color.green.opacity(0.45) : .primary.opacity(0.08), lineWidth: 0.75)
      }
    }
    .buttonStyle(TactileCardButtonStyle(cornerRadius: 9))
  }
}

struct UnitConvertLiveCardsView: View {
  let inputText: String
  let fromUnit: String
  let toUnit: String
  let onCopied: () -> Void
  @State private var copiedUnit: String?

  private var unitsTable: [String: (String, Decimal)] {
    [
      "B": ("size", 1), "KB": ("size", 1000), "MB": ("size", 1_000_000),
      "GB": ("size", 1_000_000_000), "KiB": ("size", 1024), "MiB": ("size", 1_048_576),
      "GiB": ("size", 1_073_741_824), "ms": ("time", 1), "s": ("time", 1000),
      "min": ("time", 60000), "h": ("time", 3_600_000), "bit/s": ("rate", 1),
      "Kbit/s": ("rate", 1000), "Mbit/s": ("rate", 1_000_000), "MB/s": ("rate", 8_000_000),
    ]
  }

  var body: some View {
    let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.range(of: "^[+-]?[0-9]+(?:\\.[0-9]+)?$", options: .regularExpression) != nil,
      let inputDecimal = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")),
      !inputDecimal.isNaN,
      let fromMeta = unitsTable[fromUnit] {
      let group = UnitConvertTool.compatibleUnits(fromUnit)
      ScrollView {
        VStack(alignment: .leading, spacing: 10) {
          ForEach(group, id: \.self) { target in
            if let toMeta = unitsTable[target] {
              let converted = inputDecimal * fromMeta.1 / toMeta.1
              let valueStr = NSDecimalNumber(decimal: converted).stringValue
              let active = target == toUnit
              let copied = copiedUnit == target
              Button {
                guard Clipboard.copy("\(valueStr) \(target)") else { return }
                onCopied()
                copiedUnit = target
                Task {
                  try? await Task.sleep(for: .seconds(1.2))
                  if copiedUnit == target { copiedUnit = nil }
                }
              } label: {
                HStack(spacing: 12) {
                  Text(target)
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(active ? .blue : .secondary)
                    .frame(width: 58, alignment: .leading)
                  Text(valueStr)
                    .font(.system(size: 14, weight: active ? .semibold : .medium, design: .monospaced))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                  Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 11))
                    .foregroundStyle(copied ? .green : .secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: copied)
                }
                .padding(12)
                .background(
                  RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(active ? Color.blue.opacity(0.08) : Color(nsColor: .workspaceSubtleSurface))
                )
                .overlay {
                  RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(active ? Color.blue.opacity(0.4) : .primary.opacity(0.08), lineWidth: active ? 1 : 0.75)
                }
              }
              .buttonStyle(TactileCardButtonStyle(cornerRadius: 9))
            }
          }
        }
        .padding(14)
      }
    }
  }
}

struct CssUnitLiveCardsView: View {
  let inputText: String
  let fromUnit: String
  let toUnit: String
  let optionValues: [String: String]
  let onCopied: () -> Void
  @State private var copiedUnit: String?

  var body: some View {
    if let value = Double(inputText.trimmingCharacters(in: .whitespacesAndNewlines)), value.isFinite {
      let root = Double(Int(optionValues["root"] ?? "16") ?? 16)
      let parent = Double(Int(optionValues["parent"] ?? "16") ?? 16)
      let width = Double(Int(optionValues["width"] ?? "1440") ?? 1440)
      let height = Double(Int(optionValues["height"] ?? "900") ?? 900)
      let scales: [String: Double] = ["px": 1.0, "rem": root, "em": parent, "vw": width / 100, "vh": height / 100]

      if let fromScale = scales[fromUnit] {
        let pxValue = value * fromScale
        ScrollView {
          VStack(alignment: .leading, spacing: 12) {
            StudioHeroCard {
              HStack {
                Text(L10n.tr("Pixel Scale Preview"))
                  .font(.system(size: 11.5, weight: .semibold))
                  .foregroundStyle(.secondary)
                Spacer()
                Text(String(format: "%.2f px", pxValue))
                  .font(.system(size: 12, weight: .bold, design: .monospaced))
                  .foregroundStyle(.purple)
              }
              StudioAnimatedMeter(fraction: min(max(abs(pxValue) / 320.0, 0), 1), tint: .purple, height: 8)
            }

            ForEach(["px", "rem", "em", "vw", "vh"], id: \.self) { unit in
              if let toScale = scales[unit], toScale > 0 {
                let converted = pxValue / toScale
                let text = String(format: "%.8g", converted) + unit
                let active = unit == toUnit
                let copied = copiedUnit == unit
                Button {
                  guard Clipboard.copy(text) else { return }
                  onCopied()
                  copiedUnit = unit
                  Task {
                    try? await Task.sleep(for: .seconds(1.2))
                    if copiedUnit == unit { copiedUnit = nil }
                  }
                } label: {
                  HStack(spacing: 12) {
                    Text(unit)
                      .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                      .foregroundStyle(active ? .purple : .secondary)
                      .frame(width: 44, alignment: .leading)
                    Text(text)
                      .font(.system(size: 14, weight: active ? .semibold : .medium, design: .monospaced))
                      .foregroundStyle(.primary)
                      .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                      .font(.system(size: 11))
                      .foregroundStyle(copied ? .green : .secondary)
                      .contentTransition(.symbolEffect(.replace))
                      .symbolEffect(.bounce, value: copied)
                  }
                  .padding(12)
                  .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                      .fill(active ? Color.purple.opacity(0.08) : Color(nsColor: .workspaceSubtleSurface))
                  )
                  .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                      .strokeBorder(active ? Color.purple.opacity(0.4) : .primary.opacity(0.08), lineWidth: active ? 1 : 0.75)
                  }
                }
                .buttonStyle(TactileCardButtonStyle(cornerRadius: 9))
              }
            }
          }
          .padding(14)
        }
      }
    }
  }
}

struct NumberFormatLiveCardView: View {
  let inputText: String
  let optionValues: [String: String]
  let onCopied: () -> Void
  @State private var copiedMode: String?

  private func formatDecimal(_ raw: String, scale: Int, rounding: String, grouping: Bool) -> String? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.range(of: "^[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)$", options: .regularExpression) != nil,
      trimmed.filter({ $0.isNumber }).drop(while: { $0 == "0" }).count <= 38,
      (0...20).contains(scale),
      var number = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")),
      !number.isNaN
    else { return nil }
    var rounded = Decimal()
    let mode: Decimal.RoundingMode = rounding == "bankers" ? .bankers : rounding == "down" ? .down : rounding == "up" ? .up : .plain
    NSDecimalRound(&rounded, &number, scale, mode)
    let plain = NSDecimalString(&rounded, Locale(identifier: "en_US_POSIX"))
    let negative = plain.hasPrefix("-")
    let digits = negative ? String(plain.dropFirst()) : plain
    let parts = digits.split(separator: ".", omittingEmptySubsequences: false)
    var integer = String(parts[0])
    if grouping {
      integer = String(integer.reversed().enumerated().flatMap { index, digit -> [Character] in
        index > 0 && index % 3 == 0 ? [",", digit] : [digit]
      }.reversed())
    }
    let fraction = parts.count > 1 ? String(parts[1]) : ""
    let suffix = scale == 0 ? "" : "." + fraction + String(repeating: "0", count: max(0, scale - fraction.count))
    return (negative ? "-" : "") + integer + suffix
  }

  var body: some View {
    let scale = Int(optionValues["scale"] ?? "2") ?? 2
    let activeMode = optionValues["rounding"] ?? "plain"
    let grouping = optionValues["grouping"] != "false"
    let modes = ["plain", "bankers", "down", "up"]

    if let primary = formatDecimal(inputText, scale: scale, rounding: activeMode, grouping: grouping) {
      ScrollView {
        VStack(alignment: .leading, spacing: 12) {
          StudioHeroCard {
            Text(ToolOptionLabels.title(activeMode))
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(.secondary)
            Text(primary)
              .font(.system(size: 24, weight: .bold, design: .monospaced))
              .textSelection(.enabled)
              .contentTransition(.numericText())
          }

          ForEach(modes, id: \.self) { mode in
            if let value = formatDecimal(inputText, scale: scale, rounding: mode, grouping: grouping) {
              let active = mode == activeMode
              let copied = copiedMode == mode
              Button {
                guard Clipboard.copy(value) else { return }
                onCopied()
                copiedMode = mode
                Task {
                  try? await Task.sleep(for: .seconds(1.2))
                  if copiedMode == mode { copiedMode = nil }
                }
              } label: {
                HStack(spacing: 12) {
                  Text(ToolOptionLabels.title(mode))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(active ? .blue : .secondary)
                    .frame(width: 110, alignment: .leading)
                  Text(value)
                    .font(.system(size: 13.5, weight: active ? .semibold : .medium, design: .monospaced))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                  Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 11))
                    .foregroundStyle(copied ? .green : .secondary)
                    .contentTransition(.symbolEffect(.replace))
                }
                .padding(11)
                .background(
                  RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(active ? Color.blue.opacity(0.08) : Color(nsColor: .workspaceSubtleSurface))
                )
                .overlay {
                  RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(active ? Color.blue.opacity(0.4) : .primary.opacity(0.08), lineWidth: active ? 1 : 0.75)
                }
              }
              .buttonStyle(TactileCardButtonStyle(cornerRadius: 9))
            }
          }
        }
        .padding(14)
      }
    }
  }
}
