import AppKit
import DevKitCore
import SwiftUI

/// Purpose-built Color Converter & WCAG Contrast studio input pane.
struct ColorStudioInputPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var swapAngle: Double = 0

  private var palette: [String] {
    [
      "#3478F6", "#5856D6", "#AF52DE", "#FF2D55", "#FF3B30",
      "#FF9500", "#34C759", "#00C7BE", "#1C1C1E", "#F2F2F7",
    ]
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        if session.metadata.id == "contrast" {
          contrastStudio
        } else {
          colorConverterStudio
        }
      }
      .padding(20)
      .frame(maxWidth: 660, alignment: .leading)
      .frame(maxWidth: .infinity, alignment: .topLeading)
    }
  }

  // MARK: - Color Converter

  private var parsedColor: ColorValue? { try? ColorValue.parse(session.input.text) }

  private var colorBinding: Binding<Color> {
    Binding(
      get: {
        guard let c = parsedColor else { return .accentColor }
        return Color(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: c.a)
      },
      set: { value in
        guard let color = NSColor(value).usingColorSpace(.sRGB) else { return }
        writeRGBA(r: color.redComponent, g: color.greenComponent, b: color.blueComponent, a: color.alphaComponent)
      }
    )
  }

  private func writeRGBA(r: Double, g: Double, b: Double, a: Double) {
    let clamp = { (v: Double) in min(max(v, 0), 1) }
    var hex = String(format: "#%02X%02X%02X", Int((clamp(r) * 255).rounded()), Int((clamp(g) * 255).rounded()), Int((clamp(b) * 255).rounded()))
    if clamp(a) < 0.999 {
      hex += String(format: "%02X", Int((clamp(a) * 255).rounded()))
    }
    session.input.text = hex
  }

  private var colorConverterStudio: some View {
    let swatchColor = parsedColor.map { Color(.sRGB, red: $0.r, green: $0.g, blue: $0.b, opacity: $0.a) } ?? .clear
    let lightForeground = (parsedColor?.luminance ?? 0.5) < 0.35
    let onSwatchPrimary: Color = lightForeground ? .white : .black.opacity(0.88)

    return VStack(alignment: .leading, spacing: 18) {
      ZStack {
        CheckerboardBackground(tileSize: 10)
        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(swatchColor)
        VStack(alignment: .leading, spacing: 0) {
          HStack {
            Text(parsedColor == nil ? L10n.tr("Invalid Color") : "sRGB")
              .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
              .padding(.horizontal, 8).padding(.vertical, 3)
              .background(.ultraThinMaterial, in: Capsule())
              .foregroundStyle(onSwatchPrimary)
            Spacer()
            ColorPicker(L10n.tr("Color"), selection: colorBinding, supportsOpacity: true)
              .labelsHidden()
              .scaleEffect(1.15)
              .padding(4)
              .background(.ultraThinMaterial, in: Circle())
          }

          Spacer()

          VStack(alignment: .leading, spacing: 6) {
            TextField("#3478F6 / rgb() / hsl()", text: $session.input.text)
              .textFieldStyle(.plain)
              .font(.system(size: 25, weight: .bold, design: .monospaced))
              .foregroundStyle(onSwatchPrimary)
              .onSubmit { session.run() }
              .accessibilityLabel(L10n.tr("Color Value for \(session.presentation.inputTitle)"))
            Rectangle()
              .fill(onSwatchPrimary.opacity(0.28))
              .frame(height: 1)
            if let c = parsedColor {
              Text("\(c.css) · \(c.hsl)")
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(onSwatchPrimary.opacity(0.85))
                .lineLimit(1)
            }
          }
        }
        .padding(16)
      }
      .frame(height: 184)
      .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .strokeBorder(.primary.opacity(0.1), lineWidth: 1)
      }
      .animation(StudioMotion.spring(reduceMotion), value: parsedColor?.hexValue)

      if let c = parsedColor {
        WorkbenchSection(title: L10n.tr("Channels")) {
          VStack(spacing: 8) {
            channelSlider("R", value: c.r, readout: "\(Int((c.r * 255).rounded()))", tint: .red) { next in
              writeRGBA(r: next, g: c.g, b: c.b, a: c.a)
            }
            channelSlider("G", value: c.g, readout: "\(Int((c.g * 255).rounded()))", tint: .green) { next in
              writeRGBA(r: c.r, g: next, b: c.b, a: c.a)
            }
            channelSlider("B", value: c.b, readout: "\(Int((c.b * 255).rounded()))", tint: .blue) { next in
              writeRGBA(r: c.r, g: c.g, b: next, a: c.a)
            }
            channelSlider("α", value: c.a, readout: "\(Int((c.a * 100).rounded()))%", tint: .secondary) { next in
              writeRGBA(r: c.r, g: c.g, b: c.b, a: next)
            }
          }

          VStack(alignment: .leading, spacing: 6) {
            Text(L10n.tr("Tints & Shades"))
              .font(.system(size: 11, weight: .medium))
              .foregroundStyle(.secondary)
            HStack(spacing: 6) {
              ForEach([0.4, 0.2, 0.0, -0.2, -0.4], id: \.self) { factor in
                let adjusted: (Double, Double, Double) = factor >= 0
                  ? (c.r + (1 - c.r) * factor, c.g + (1 - c.g) * factor, c.b + (1 - c.b) * factor)
                  : (c.r * (1 + factor), c.g * (1 + factor), c.b * (1 + factor))
                let swatch = Color(.sRGB, red: adjusted.0, green: adjusted.1, blue: adjusted.2, opacity: c.a)
                let hex = String(
                  format: "#%02X%02X%02X",
                  Int((adjusted.0 * 255).rounded()),
                  Int((adjusted.1 * 255).rounded()),
                  Int((adjusted.2 * 255).rounded())
                )
                Button {
                  session.input.text = hex
                } label: {
                  RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(swatch)
                    .frame(maxWidth: .infinity)
                    .frame(height: 22)
                    .overlay {
                      RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(.primary.opacity(factor == 0 ? 0.35 : 0.1), lineWidth: factor == 0 ? 1.5 : 0.75)
                    }
                }
                .buttonStyle(.plain)
                .help(hex)
              }
            }
          }
          .padding(.top, 4)
        }
      }

      WorkbenchSection(title: L10n.tr("Quick Colors")) {
        HStack(spacing: 7) {
          ForEach(palette, id: \.self) { hex in
            let parsed = try? ColorValue.parse(hex)
            let swatch = parsed.map { Color(.sRGB, red: $0.r, green: $0.g, blue: $0.b) } ?? .accentColor
            let active = session.input.text.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(hex) == .orderedSame
            Button {
              session.input.text = hex
            } label: {
              RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(swatch)
                .frame(maxWidth: .infinity)
                .frame(height: 28)
                .overlay {
                  RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(active ? Color.accentColor : .primary.opacity(0.14), lineWidth: active ? 2 : 0.75)
                }
            }
            .buttonStyle(TactileCardButtonStyle(cornerRadius: 7, pressScale: 0.94))
            .help(hex)
            .accessibilityLabel(hex)
          }
        }
      }
    }
  }

  private func channelSlider(_ name: String, value: Double, readout: String, tint: Color, onChange: @escaping (Double) -> Void) -> some View {
    HStack(spacing: 10) {
      Text(name)
        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
        .foregroundStyle(tint)
        .frame(width: 14, alignment: .leading)
      Slider(value: Binding(get: { value }, set: { onChange($0) }), in: 0...1)
        .tint(tint)
        .controlSize(.small)
      Text(readout)
        .font(.system(size: 11, design: .monospaced))
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .frame(width: 36, alignment: .trailing)
    }
  }

  // MARK: - Contrast Studio

  private var backgroundField: OptionField<T.Options>? {
    T.fields.first { $0.id == "background" }
  }

  private var backgroundText: Binding<String> {
    Binding(
      get: { backgroundField?.read(session.options) ?? "#3478F6" },
      set: { backgroundField?.write(&session.options, $0) }
    )
  }

  private var contrastStudio: some View {
    let fgParsed = try? ColorValue.parse(session.input.text)
    let bgParsed = try? ColorValue.parse(backgroundText.wrappedValue)
    let fgColor = fgParsed.map { Color(.sRGB, red: $0.r, green: $0.g, blue: $0.b, opacity: $0.a) } ?? .primary
    let bgColor = bgParsed.map { Color(.sRGB, red: $0.r, green: $0.g, blue: $0.b, opacity: $0.a) } ?? .accentColor
    let rawRatio: Double? = {
      guard let fg = fgParsed, let bg = bgParsed, fg.a == 1, bg.a == 1 else { return nil }
      return (max(fg.luminance, bg.luminance) + 0.05) / (min(fg.luminance, bg.luminance) + 0.05)
    }()

    return VStack(alignment: .leading, spacing: 20) {
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Text(L10n.tr("Aa Text Contrast Preview"))
            .font(.system(size: 20, weight: .bold))
          Spacer()
          if let rawRatio {
            Text(String(format: "%.2f:1", rawRatio))
              .font(.system(size: 13, weight: .bold, design: .monospaced))
              .padding(.horizontal, 10).padding(.vertical, 4)
              .background(fgColor.opacity(0.15), in: Capsule())
          }
        }
        Text(L10n.tr("The quick brown fox jumps over the lazy dog. 0123456789"))
          .font(.system(size: 13.5))
          .opacity(0.92)
        HStack(spacing: 10) {
          Text(L10n.tr("Primary Button"))
            .font(.system(size: 11.5, weight: .semibold))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .overlay { Capsule().strokeBorder(fgColor.opacity(0.5), lineWidth: 1) }
          Text(L10n.tr("Large Text 18pt+"))
            .font(.system(size: 11.5))
            .opacity(0.82)
        }
      }
      .foregroundStyle(fgColor)
      .padding(18)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(bgColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .strokeBorder(.primary.opacity(0.1), lineWidth: 1)
      }

      if let rawRatio {
        StudioHeroCard {
          HStack {
            Text(L10n.tr("Contrast Ratio"))
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(.secondary)
            Spacer()
            HStack(spacing: 8) {
              thresholdBadge("AA 3:1", passed: rawRatio >= 3.0)
              thresholdBadge("AA 4.5:1", passed: rawRatio >= 4.5)
              thresholdBadge("AAA 7:1", passed: rawRatio >= 7.0)
            }
          }
          StudioAnimatedMeter(
            fraction: min(max((rawRatio - 1.0) / 20.0, 0), 1),
            tint: rawRatio >= 4.5 ? Color.green : rawRatio >= 3.0 ? Color.orange : Color.red,
            height: 7
          )
        }
      }

      HStack(spacing: 10) {
        compactColorColumn(
          title: L10n.tr("Foreground Color"),
          text: $session.input.text,
          parsed: fgParsed
        )
        Button {
          withAnimation(StudioMotion.bouncy(reduceMotion)) {
            swapAngle += 180
            let fg = session.input.text
            let bg = backgroundText.wrappedValue
            session.input.text = bg
            backgroundText.wrappedValue = fg
          }
        } label: {
          Image(systemName: "arrow.left.arrow.right")
            .font(.system(size: 12, weight: .semibold))
            .rotationEffect(.degrees(swapAngle))
            .frame(width: 32, height: 32)
        }
        .buttonStyle(PaneHeaderButtonStyle(highlighted: true))
        .help(L10n.tr("Swap Foreground and Background"))
        .accessibilityLabel(L10n.tr("Swap Foreground and Background"))

        compactColorColumn(
          title: L10n.tr("Background Color"),
          text: backgroundText,
          parsed: bgParsed
        )
      }
    }
  }

  private func thresholdBadge(_ title: String, passed: Bool) -> some View {
    Text(title)
      .font(.system(size: 10, weight: .semibold, design: .monospaced))
      .foregroundStyle(passed ? Color.green : .secondary)
      .padding(.horizontal, 6).padding(.vertical, 2)
      .background(passed ? Color.green.opacity(0.12) : .primary.opacity(0.05), in: Capsule())
  }

  private func compactColorColumn(title: String, text: Binding<String>, parsed: ColorValue?) -> some View {
    let pickerBinding = Binding<Color>(
      get: {
        guard let c = parsed else { return .accentColor }
        return Color(.sRGB, red: c.r, green: c.g, blue: c.b)
      },
      set: { value in
        guard let color = NSColor(value).usingColorSpace(.sRGB) else { return }
        let channels = [color.redComponent, color.greenComponent, color.blueComponent]
        text.wrappedValue = "#" + channels.map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
      }
    )
    return VStack(alignment: .leading, spacing: 6) {
      Text(title)
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(.secondary)
      HStack(spacing: 8) {
        ColorPicker(title, selection: pickerBinding, supportsOpacity: false)
          .labelsHidden()
          .frame(width: 26, height: 24)
        TextField("#FFFFFF", text: text)
          .textFieldStyle(.plain)
          .font(.system(size: 15, weight: .medium, design: .monospaced))
          .onSubmit { session.run() }
          .accessibilityLabel(L10n.tr("Color Value for \(title)"))
      }
      .padding(.horizontal, 10).padding(.vertical, 8)
      .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Live HEX / RGB / HSL + WCAG contrast-on-white/black cards for Color Converter.
struct ColorLiveFormatsView: View {
  let text: String
  let onCopied: () -> Void
  @State private var copiedKey: String?

  var body: some View {
    if let c = try? ColorValue.parse(text) {
      let entries: [(String, String)] = [
        ("HEX", c.hexValue),
        ("RGB", c.css),
        ("HSL", c.hsl),
      ]
      ScrollView {
        VStack(alignment: .leading, spacing: 12) {
          ForEach(entries, id: \.0) { label, value in
            let copied = copiedKey == label
            Button {
              if Clipboard.copy(value) {
                onCopied()
                copiedKey = label
                Task {
                  try? await Task.sleep(for: .seconds(1.2))
                  if copiedKey == label { copiedKey = nil }
                }
              }
            } label: {
              HStack(spacing: 12) {
                Text(label)
                  .font(.system(size: 11, weight: .bold, design: .monospaced))
                  .foregroundStyle(.purple)
                  .frame(width: 42, alignment: .leading)
                Text(value)
                  .font(.system(size: 13.5, weight: .medium, design: .monospaced))
                  .foregroundStyle(.primary)
                  .textSelection(.enabled)
                Spacer()
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                  .font(.system(size: 11))
                  .foregroundStyle(copied ? Color.green : .secondary)
                  .contentTransition(.symbolEffect(.replace))
                  .symbolEffect(.bounce, value: copied)
              }
              .padding(12)
              .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
              .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                  .strokeBorder(copied ? Color.green.opacity(0.45) : .primary.opacity(0.08), lineWidth: 0.75)
              }
            }
            .buttonStyle(TactileCardButtonStyle(cornerRadius: 9))
          }

          HStack(spacing: 10) {
            previewBadge(bg: .white, fg: Color(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: c.a), title: L10n.tr("On Light"))
            previewBadge(bg: Color(white: 0.1), fg: Color(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: c.a), title: L10n.tr("On Dark"))
          }
        }
        .padding(16)
      }
    }
  }

  private func previewBadge(bg: Color, fg: Color, title: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("Aa Sample")
        .font(.system(size: 16, weight: .semibold))
        .foregroundStyle(fg)
      Text(title)
        .font(.system(size: 10.5))
        .foregroundStyle(fg.opacity(0.8))
    }
    .padding(12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(bg, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 9, style: .continuous)
        .strokeBorder(.primary.opacity(0.09), lineWidth: 0.75)
    }
  }
}

struct ContrastLiveMatrixView: View {
  let foregroundHex: String
  let backgroundHex: String
  let onCopied: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var copied = false

  var body: some View {
    if let fg = try? ColorValue.parse(foregroundHex),
      let bg = try? ColorValue.parse(backgroundHex),
      fg.a == 1, bg.a == 1 {
      let ratio = (max(fg.luminance, bg.luminance) + 0.05) / (min(fg.luminance, bg.luminance) + 0.05)
      let ratioStr = String(format: "%.2f:1", ratio)
      let cards: [(title: String, threshold: String, passed: Bool)] = [
        (L10n.tr("Normal Text (AA)"), "≥ 4.5:1", ratio >= 4.5),
        (L10n.tr("Large Text (AA)"), "≥ 3.0:1", ratio >= 3.0),
        (L10n.tr("Normal Text (AAA)"), "≥ 7.0:1", ratio >= 7.0),
        (L10n.tr("Large Text (AAA)"), "≥ 4.5:1", ratio >= 4.5),
      ]

      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          StudioHeroCard {
            HStack {
              VStack(alignment: .leading, spacing: 2) {
                Text(L10n.tr("Contrast Ratio"))
                  .font(.system(size: 11.5, weight: .semibold))
                  .foregroundStyle(.secondary)
                Text(ratioStr)
                  .font(.system(size: 28, weight: .bold, design: .rounded))
                  .monospacedDigit()
                  .contentTransition(.numericText())
              }
              Spacer()
              Button {
                guard Clipboard.copy(ratioStr) else { return }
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
            StudioAnimatedMeter(
              fraction: min(max((ratio - 1.0) / 20.0, 0), 1),
              tint: ratio >= 4.5 ? .green : ratio >= 3.0 ? .orange : .red,
              height: 7
            )
          }

          LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], spacing: 10) {
            ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
              VStack(alignment: .leading, spacing: 8) {
                HStack {
                  Image(systemName: card.passed ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(card.passed ? Color.green : Color.red)
                    .contentTransition(.symbolEffect(.replace))
                  Spacer()
                  Text(card.threshold)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                }
                Text(card.title)
                  .font(.system(size: 12.5, weight: .semibold))
                  .foregroundStyle(.primary)
                Text(card.passed ? L10n.tr("Pass") : L10n.tr("Failed"))
                  .font(.system(size: 11, weight: .semibold))
                  .foregroundStyle(card.passed ? Color.green : Color.red)
              }
              .padding(12)
              .frame(maxWidth: .infinity, alignment: .leading)
              .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
              .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                  .strokeBorder((card.passed ? Color.green : Color.red).opacity(0.28), lineWidth: 0.75)
              }
            }
          }
          .animation(StudioMotion.snappy(reduceMotion), value: ratioStr)
        }
        .padding(16)
      }
    }
  }
}
