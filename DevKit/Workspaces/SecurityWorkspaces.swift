import DevKitCore
import SwiftUI

// MARK: - JWT Workbench

/// Live 3-part structural ribbon + HS256 verification bar for JWT Workspace.
struct JwtWorkbenchBar<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @State private var revealSecret = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var verifyField: OptionField<T.Options>? { T.fields.first { $0.id == "verify" } }
  private var keyField: OptionField<T.Options>? { T.fields.first { $0.id == "key" } }

  private var verifyBinding: Binding<Bool> {
    Binding(
      get: { verifyField?.read(session.options) == "true" },
      set: { verifyField?.write(&session.options, String($0)) }
    )
  }

  private var keyBinding: Binding<String> {
    Binding(
      get: { keyField?.read(session.options) ?? "" },
      set: { keyField?.write(&session.options, $0) }
    )
  }

  private var tokenParts: [String] {
    let trimmed = session.input.text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return [] }
    return trimmed.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 10) {
        HStack(spacing: 6) {
          segmentPill(L10n.tr("Header"), count: tokenParts.indices.contains(0) ? tokenParts[0].count : 0, tint: .pink)
          Text(".").foregroundStyle(.tertiary).font(.system(size: 12, weight: .bold, design: .monospaced))
          segmentPill(L10n.tr("Payload"), count: tokenParts.indices.contains(1) ? tokenParts[1].count : 0, tint: .purple)
          Text(".").foregroundStyle(.tertiary).font(.system(size: 12, weight: .bold, design: .monospaced))
          segmentPill(L10n.tr("Signature"), count: tokenParts.indices.contains(2) ? tokenParts[2].count : 0, tint: .cyan)
        }

        if !tokenParts.isEmpty {
          let validParts = tokenParts.count == 3 && tokenParts[0].count > 0 && tokenParts[1].count > 0
          Label(
            validParts ? L10n.tr("3 parts") : L10n.tr("Incomplete"),
            systemImage: validParts ? "checkmark.circle.fill" : "exclamationmark.circle"
          )
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(validParts ? Color.green : .secondary)
        }

        Spacer(minLength: 8)

        Toggle(L10n.tr("Verify HS256 Signature"), isOn: Binding(
          get: { verifyBinding.wrappedValue },
          set: { next in
            withAnimation(StudioMotion.snappy(reduceMotion)) {
              verifyBinding.wrappedValue = next
            }
          }
        ))
          .toggleStyle(.switch)
          .controlSize(.small)
          .font(.system(size: 12, weight: .medium))
      }

      if verifyBinding.wrappedValue, keyField != nil {
        HStack(spacing: 8) {
          Image(systemName: "key.fill")
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
          Text(L10n.tr("HS256 Key"))
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .fixedSize()
          Group {
            if revealSecret {
              TextField(L10n.tr("Enter HS256 secret key"), text: keyBinding)
            } else {
              SecureField(L10n.tr("Enter HS256 secret key"), text: keyBinding)
            }
          }
          .textFieldStyle(.roundedBorder)
          .font(.system(size: 12, design: .monospaced))
          .onSubmit { session.run() }

          Button { revealSecret.toggle() } label: {
            Image(systemName: revealSecret ? "eye.slash" : "eye")
              .font(.system(size: 11.5))
          }
          .buttonStyle(PaneHeaderButtonStyle())
          .help(revealSecret ? L10n.tr("Hide Key") : L10n.tr("Show Key"))
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
      }
    }
    .animation(StudioMotion.snappy(reduceMotion), value: verifyBinding.wrappedValue)
    .padding(.horizontal, 14).padding(.vertical, 9)
    .flushWorkbenchRibbon()
  }

  private func segmentPill(_ title: String, count: Int, tint: Color) -> some View {
    HStack(spacing: 5) {
      Circle().fill(count > 0 ? tint : tint.opacity(0.3)).frame(width: 6, height: 6)
      Text(title).font(.system(size: 11, weight: .medium))
      if count > 0 {
        Text("\(count)")
          .font(.system(size: 10, design: .monospaced))
          .monospacedDigit()
          .foregroundStyle(.secondary)
          .contentTransition(.numericText())
      }
    }
    .padding(.horizontal, 7).padding(.vertical, 3)
    .background(tint.opacity(count > 0 ? 0.1 : 0.04), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
  }
}

/// Dedicated Header + Payload decoded cards for JWT Workspace.
struct JwtDecodedResultView: View {
  let rows: [ResultRow]
  let fontSize: CGFloat
  let isCurrent: Bool
  let onCopied: () -> Void

  var body: some View {
    let headerRow = rows.first { $0.label == L10n.tr("Header") }
    let payloadRow = rows.first { $0.label == L10n.tr("Payload") }
    let remaining = rows.filter { $0.label != L10n.tr("Header") && $0.label != L10n.tr("Payload") }

    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        if let headerRow {
          JwtSegmentCard(title: headerRow.label, subtitle: "JOSE Header", value: headerRow.value, tint: .pink, fontSize: fontSize, isCurrent: isCurrent, onCopied: onCopied)
        }
        if let payloadRow {
          JwtSegmentCard(title: payloadRow.label, subtitle: "Claims", value: payloadRow.value, tint: .purple, fontSize: fontSize, isCurrent: isCurrent, onCopied: onCopied)
        }
        if !remaining.isEmpty {
          VStack(spacing: 0) {
            ForEach(Array(remaining.enumerated()), id: \.offset) { index, row in
              HStack(alignment: .top, spacing: 12) {
                Text(row.label)
                  .font(.system(size: 11.5, weight: .semibold))
                  .foregroundStyle(.secondary)
                  .frame(minWidth: 96, alignment: .leading)
                Text(row.value)
                  .font(.system(size: 12, design: .monospaced))
                  .textSelection(.enabled)
                  .frame(maxWidth: .infinity, alignment: .leading)
              }
              .padding(.horizontal, 12).padding(.vertical, 9)
              if index < remaining.count - 1 { Divider().opacity(0.45) }
            }
          }
          .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
          .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
              .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
          }
        }
      }
      .padding(14)
    }
  }
}

private struct JwtSegmentCard: View {
  let title: String
  let subtitle: String
  let value: String
  let tint: Color
  let fontSize: CGFloat
  let isCurrent: Bool
  let onCopied: () -> Void
  @State private var copied = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 8) {
        Circle().fill(tint).frame(width: 7, height: 7)
        Text(title).font(.system(size: 12, weight: .semibold))
        Text(subtitle)
          .font(.system(size: 10, design: .monospaced))
          .foregroundStyle(.tertiary)
        Spacer()
        Button {
          guard Clipboard.copy(value) else { return }
          onCopied()
          copied = true
          Task {
            try? await Task.sleep(for: .seconds(1.2))
            copied = false
          }
        } label: {
          Label(copied ? L10n.tr("Copied") : L10n.tr("Copy"), systemImage: copied ? "checkmark" : "doc.on.doc")
        }
        .buttonStyle(PaneHeaderButtonStyle(highlighted: copied))
        .disabled(!isCurrent)
      }
      .padding(.horizontal, 12).padding(.vertical, 8)
      .background(tint.opacity(0.07))
      .overlay(alignment: .bottom) { Divider().opacity(0.45) }

      HighlightedText(text: value, language: .json, fontSize: fontSize)
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(nsColor: .workspaceSubtleSurface))
    }
    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    .overlay(alignment: .leading) {
      Rectangle().fill(tint).frame(width: 3)
    }
    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .strokeBorder(.primary.opacity(0.09), lineWidth: 0.75)
    }
  }
}

// MARK: - Hash & HMAC Workbench

/// Dedicated algorithm & key configuration bar for Hash Digest and HMAC.
struct CryptoWorkbenchBar<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @State private var revealKey = false

  private var algoField: OptionField<T.Options>? { T.fields.first { $0.id == "algorithm" } }
  private var uppercaseField: OptionField<T.Options>? { T.fields.first { $0.id == "uppercase" } }
  private var keyField: OptionField<T.Options>? { T.fields.first { $0.id == "key" } }
  private var keyFormatField: OptionField<T.Options>? { T.fields.first { $0.id == "keyFormat" } }
  private var outputField: OptionField<T.Options>? { T.fields.first { $0.id == "output" } }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 12) {
        if let algoField, case .choice(let algos) = algoField.kind {
          let binding = Binding(get: { algoField.read(session.options) }, set: { algoField.write(&session.options, $0) })
          HStack(spacing: 8) {
            Text(algoField.label).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.secondary)
            SlidingPillBar(
              options: algos.map { SlidingPillOption(id: $0, title: $0, tint: .pink) },
              selection: binding,
              compact: true
            )
            if ["MD5", "SHA-1"].contains(binding.wrappedValue) {
              Text(L10n.tr("Legacy"))
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.orange)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(.orange.opacity(0.12), in: Capsule())
            }
          }
        }

        if let keyFormatField, case .choice(let formats) = keyFormatField.kind {
          let binding = Binding(get: { keyFormatField.read(session.options) }, set: { keyFormatField.write(&session.options, $0) })
          HStack(spacing: 6) {
            Text(keyFormatField.label).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.secondary)
            SlidingPillBar(
              options: formats.map { SlidingPillOption(id: $0, title: ToolOptionLabels.title($0), tint: .pink) },
              selection: binding,
              compact: true
            )
          }
        }

        if let outputField, case .choice(let outputs) = outputField.kind {
          let binding = Binding(get: { outputField.read(session.options) }, set: { outputField.write(&session.options, $0) })
          HStack(spacing: 6) {
            Text(outputField.label).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.secondary)
            SlidingPillBar(
              options: outputs.map { SlidingPillOption(id: $0, title: ToolOptionLabels.title($0), tint: .pink) },
              selection: binding,
              compact: true
            )
          }
        }

        Spacer(minLength: 8)

        if let uppercaseField {
          Toggle(uppercaseField.label, isOn: Binding(
            get: { uppercaseField.read(session.options) == "true" },
            set: { uppercaseField.write(&session.options, String($0)) }
          ))
          .toggleStyle(.switch)
          .controlSize(.small)
          .font(.system(size: 12, weight: .medium))
        }
      }

      if let keyField {
        let keyBinding = Binding(get: { keyField.read(session.options) }, set: { keyField.write(&session.options, $0) })
        HStack(spacing: 8) {
          Image(systemName: "key.fill")
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
          Text(keyField.label)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .fixedSize()
          Group {
            if revealKey {
              TextField(L10n.tr("Enter a secret key"), text: keyBinding)
            } else {
              SecureField(L10n.tr("Enter a secret key"), text: keyBinding)
            }
          }
          .textFieldStyle(.roundedBorder)
          .font(.system(size: 12, design: .monospaced))
          .onSubmit { session.run() }
          .overlay {
            if session.error != nil && keyBinding.wrappedValue.isEmpty {
              RoundedRectangle(cornerRadius: 5).strokeBorder(.red.opacity(0.65)).allowsHitTesting(false)
            }
          }
          Button { revealKey.toggle() } label: {
            Image(systemName: revealKey ? "eye.slash" : "eye")
              .font(.system(size: 11.5))
          }
          .buttonStyle(PaneHeaderButtonStyle())
          .help(revealKey ? L10n.tr("Hide Key") : L10n.tr("Show Key"))
        }
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 9)
    .flushWorkbenchRibbon()
  }
}

/// Focused showcase card for single-line Hash and HMAC digests.
struct DigestResultCardView: View {
  let text: String
  let algorithm: String
  let isCurrent: Bool
  let onCopy: () -> Void
  @State private var copied = false
  @State private var grouped = false

  private var bitLength: Int? {
    switch algorithm {
    case "MD5": 128
    case "SHA-1": 160
    case "SHA-256": 256
    case "SHA-512": 512
    default: nil
    }
  }

  private var formattedText: String {
    guard grouped else { return text }
    var out = ""
    for (idx, ch) in text.enumerated() {
      if idx > 0 && idx % 8 == 0 { out.append(" ") }
      out.append(ch)
    }
    return out
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        VStack(alignment: .leading, spacing: 12) {
          HStack(spacing: 8) {
            Text(algorithm)
              .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
              .foregroundStyle(.pink)
              .padding(.horizontal, 8).padding(.vertical, 3)
              .background(.pink.opacity(0.12), in: Capsule())
            if let bitLength {
              Text("\(bitLength)-bit")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
            }
            Text("·").foregroundStyle(.tertiary)
            Text(L10n.tr("Characters: \(text.count)"))
              .font(.system(size: 11))
              .foregroundStyle(.secondary)
              .monospacedDigit()
            Spacer()
            Button {
              grouped.toggle()
            } label: {
              Label(L10n.tr("Grouped"), systemImage: grouped ? "rectangle.split.3x1.fill" : "rectangle.split.3x1")
            }
            .buttonStyle(PaneHeaderButtonStyle(highlighted: grouped))

            Button {
              onCopy()
              copied = true
              Task {
                try? await Task.sleep(for: .seconds(1.2))
                copied = false
              }
            } label: {
              Label(copied ? L10n.tr("Copied") : L10n.tr("Copy"), systemImage: copied ? "checkmark" : "doc.on.doc")
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: copied)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(!isCurrent)
          }

          Text(formattedText)
            .font(.system(size: 15, weight: .medium, design: .monospaced))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(nsColor: .workspaceCard), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
            }
        }
        .padding(14)
        .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
        }
      }
      .padding(16)
    }
  }
}

struct HashLiveMultiDigestView: View {
  let inputText: String
  let selectedAlgorithm: String
  let uppercase: Bool
  let onCopied: () -> Void
  @State private var copiedAlgo: String? = nil

  private var rows: [(algo: String, bits: Int, legacy: Bool, digest: String)] {
    let data = Data(inputText.utf8)
    let defs: [(String, Int, Bool)] = [
      ("MD5", 128, true),
      ("SHA-1", 160, true),
      ("SHA-256", 256, false),
      ("SHA-512", 512, false),
    ]
    return defs.map { algo, bits, legacy in
      let raw = Digest.compute(data, algorithm: algo)
      return (algo, bits, legacy, uppercase ? raw.uppercased() : raw)
    }
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 10) {
        ForEach(rows, id: \.algo) { item in
          let active = item.algo == selectedAlgorithm
          let copied = copiedAlgo == item.algo
          VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
              Text(item.algo)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(active ? .pink : .primary)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background((active ? Color.pink : Color.secondary).opacity(0.12), in: Capsule())
              Text("\(item.bits)-bit")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
              if item.legacy {
                Text(L10n.tr("Legacy"))
                  .font(.system(size: 10, weight: .semibold))
                  .foregroundStyle(.orange)
                  .padding(.horizontal, 6).padding(.vertical, 2)
                  .background(.orange.opacity(0.12), in: Capsule())
              }
              Spacer()
              Button {
                guard Clipboard.copy(item.digest) else { return }
                onCopied()
                copiedAlgo = item.algo
                Task {
                  try? await Task.sleep(for: .seconds(1.2))
                  if copiedAlgo == item.algo { copiedAlgo = nil }
                }
              } label: {
                Label(copied ? L10n.tr("Copied") : L10n.tr("Copy"), systemImage: copied ? "checkmark" : "doc.on.doc")
                  .contentTransition(.symbolEffect(.replace))
                  .symbolEffect(.bounce, value: copied)
              }
              .buttonStyle(PaneHeaderButtonStyle(highlighted: copied))
            }

            Text(item.digest)
              .font(.system(size: 12.5, weight: .medium, design: .monospaced))
              .foregroundStyle(.primary)
              .textSelection(.enabled)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(12)
          .background(Color(nsColor: active ? .workspaceCard : .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
          .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .strokeBorder(active ? Color.pink.opacity(0.45) : .primary.opacity(0.08), lineWidth: active ? 1 : 0.75)
          }
        }
      }
      .padding(14)
    }
  }
}

// MARK: - Certificate Result View

/// Dedicated X.509 Certificate summary card above detail rows.
struct CertificateResultView: View {
  let rows: [ResultRow]
  let fontSize: CGFloat
  let isCurrent: Bool
  let onCopied: () -> Void

  var body: some View {
    let subject = rows.first { $0.label == L10n.tr("Certificate Subject") }?.value
    let sha256 = rows.first { $0.label == "SHA-256" }?.value
    let detailRows = rows.filter { $0.label != L10n.tr("Certificate Subject") && $0.label != "SHA-256" }

    VStack(spacing: 0) {
      if subject != nil || sha256 != nil {
        HStack(alignment: .top, spacing: 12) {
          ToolIconTile(symbol: "checkmark.shield.fill", tint: .pink, size: 38)
          VStack(alignment: .leading, spacing: 4) {
            if let subject {
              Text(subject)
                .font(.system(size: 14, weight: .semibold))
                .textSelection(.enabled)
            }
            if let sha256 {
              HStack(spacing: 6) {
                Text("SHA-256")
                  .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                  .foregroundStyle(.secondary)
                Text(sha256)
                  .font(.system(size: 11, design: .monospaced))
                  .foregroundStyle(.secondary)
                  .lineLimit(1)
                  .truncationMode(.middle)
                  .textSelection(.enabled)
              }
            }
          }
          Spacer(minLength: 4)
        }
        .padding(14)
        .background(Color(nsColor: .workspaceSubtleSurface))
        .overlay(alignment: .bottom) { Divider().opacity(0.55) }
      }

      ResultKeyValueTable(
        rows: detailRows.isEmpty ? rows : detailRows,
        report: nil,
        toolID: "pem-certificate",
        fontSize: fontSize,
        isCurrent: isCurrent,
        onCopied: onCopied
      )
    }
  }
}

/// Live local preview for JWT tokens before clicking Run/Verify.
struct JwtLiveInspectorView: View {
  let token: String
  let fontSize: CGFloat
  let onCopied: () -> Void

  private var decoded: (header: String, payload: String, claims: [(String, String, Color)])? {
    let parts = token.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 3 else { return nil }
    guard let headerData = try? Base64Codec.decode(String(parts[0]), urlSafe: true),
      let payloadData = try? Base64Codec.decode(String(parts[1]), urlSafe: true),
      let headerObj = try? JSONSerialization.jsonObject(with: headerData),
      let payloadObj = try? JSONSerialization.jsonObject(with: payloadData),
      let headerPretty = try? JSONSerialization.data(withJSONObject: headerObj, options: [.prettyPrinted, .sortedKeys]),
      let payloadPretty = try? JSONSerialization.data(withJSONObject: payloadObj, options: [.prettyPrinted, .sortedKeys]),
      let headerStr = String(data: headerPretty, encoding: .utf8),
      let payloadStr = String(data: payloadPretty, encoding: .utf8)
    else { return nil }

    var claims: [(String, String, Color)] = []
    if let dict = payloadObj as? [String: Any] {
      let now = Date().timeIntervalSince1970
      let relative = RelativeDateTimeFormatter()
      relative.unitsStyle = .abbreviated
      for key in ["exp", "nbf", "iat"] {
        if let num = dict[key] as? NSNumber {
          let date = Date(timeIntervalSince1970: num.doubleValue)
          let formatted = Dates.display(date, timeZone: .current, milliseconds: false)
          let tint: Color = key == "exp" ? (now >= num.doubleValue ? .red : .green) : .secondary
          let rel = key == "exp" ? " · \(relative.localizedString(for: date, relativeTo: Date()))" : ""
          claims.append((key, formatted + rel, tint))
        }
      }
    }
    return (headerStr, payloadStr, claims)
  }

  var body: some View {
    if let decoded {
      VStack(spacing: 0) {
        HStack(spacing: 8) {
          Image(systemName: "info.circle").font(.system(size: 11.5)).foregroundStyle(.secondary)
          Text(L10n.tr("Live Preview · Run ⌘↩︎ for official inspection or signature verification"))
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
          Spacer()
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(Color(nsColor: .workspaceSubtleSurface))
        .overlay(alignment: .bottom) { Divider().opacity(0.45) }

        ScrollView {
          VStack(alignment: .leading, spacing: 12) {
            if !decoded.claims.isEmpty {
              HStack(spacing: 8) {
                ForEach(decoded.claims, id: \.0) { key, value, tint in
                  HStack(spacing: 5) {
                    Text(key).font(.system(size: 10.5, weight: .bold, design: .monospaced)).foregroundStyle(tint)
                    Text(value).font(.system(size: 10.5, design: .monospaced)).foregroundStyle(.secondary)
                  }
                  .padding(.horizontal, 8).padding(.vertical, 4)
                  .background(tint.opacity(0.08), in: Capsule())
                }
              }
            }
            JwtSegmentCard(title: L10n.tr("Header"), subtitle: "JOSE Header", value: decoded.header, tint: .pink, fontSize: fontSize, isCurrent: true, onCopied: onCopied)
            JwtSegmentCard(title: L10n.tr("Payload"), subtitle: "Claims", value: decoded.payload, tint: .purple, fontSize: fontSize, isCurrent: true, onCopied: onCopied)
          }
          .padding(14)
        }
      }
    }
  }
}
