import AppKit
import DevKitCore
import SwiftUI

/// Subtle 8pt checkerboard canvas using a cached tiled NSImage (zero per-frame Canvas path redraws).
struct CheckerboardBackground: View {
  var tileSize: CGFloat = 8
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    let dark = colorScheme == .dark
    let tileImage = patternImage(dark: dark, tile: max(4, tileSize))
    Image(nsImage: tileImage)
      .resizable(resizingMode: .tile)
      .allowsHitTesting(false)
  }

  private func patternImage(dark: Bool, tile: CGFloat) -> NSImage {
    let key = CheckerTileKey(dark: dark, size: Int(tile.rounded()))
    if let existing = CheckerTileCache.shared[key] { return existing }
    let s = CGFloat(key.size)
    let imgSize = NSSize(width: s * 2, height: s * 2)
    let image = NSImage(size: imgSize, flipped: false) { _ in
      let lightColor = dark ? NSColor(white: 0.22, alpha: 1) : NSColor(white: 0.94, alpha: 1)
      let darkColor = dark ? NSColor(white: 0.17, alpha: 1) : NSColor(white: 0.88, alpha: 1)
      lightColor.setFill()
      NSRect(origin: .zero, size: imgSize).fill()
      darkColor.setFill()
      NSRect(x: 0, y: 0, width: s, height: s).fill()
      NSRect(x: s, y: s, width: s, height: s).fill()
      return true
    }
    CheckerTileCache.shared[key] = image
    return image
  }
}

private struct CheckerTileKey: Hashable {
  let dark: Bool
  let size: Int
}

@MainActor private enum CheckerTileCache {
  static var shared: [CheckerTileKey: NSImage] = [:]
}

/// Borderless, direct-manipulation large numeric/command input with subtle focus underline.
struct StudioHeroInputField<Accessory: View>: View {
  let placeholder: String
  @Binding var text: String
  var fontSize: CGFloat = 28
  var accent: Color = .accentColor
  var onSubmit: () -> Void = {}
  @ViewBuilder var accessory: () -> Accessory
  @FocusState private var focused: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline, spacing: 10) {
        TextField(placeholder, text: $text)
          .textFieldStyle(.plain)
          .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
          .focused($focused)
          .onSubmit(onSubmit)
        accessory()
      }
      Rectangle()
        .fill(focused ? accent.opacity(0.65) : Color.primary.opacity(0.1))
        .frame(height: focused ? 1.5 : 1)
        .animation(.easeOut(duration: 0.14), value: focused)
    }
    .padding(.vertical, 4)
  }
}

extension StudioHeroInputField where Accessory == EmptyView {
  init(
    placeholder: String,
    text: Binding<String>,
    fontSize: CGFloat = 28,
    accent: Color = .accentColor,
    onSubmit: @escaping () -> Void = {}
  ) {
    self.placeholder = placeholder
    self._text = text
    self.fontSize = fontSize
    self.accent = accent
    self.onSubmit = onSubmit
    self.accessory = { EmptyView() }
  }
}

/// Lightweight single-line frameless command strip without stacked title/summary banners.
struct StudioCommandStrip<Content: View>: View {
  @ViewBuilder var content: () -> Content
  var body: some View {
    HStack(spacing: 10) {
      content()
    }
    .padding(.horizontal, 12).padding(.vertical, 7)
    .frame(maxWidth: .infinity, alignment: .leading)
    .flushWorkbenchRibbon()
  }
}

/// Clean borderless studio section header + content directly on the workspace canvas.
struct WorkbenchSection<Content: View>: View {
  var title: String? = nil
  var subtitle: String? = nil
  @ViewBuilder var content: () -> Content
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if title != nil || subtitle != nil {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          if let title {
            Text(title)
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(.secondary)
          }
          Spacer(minLength: 4)
          if let subtitle {
            Text(subtitle)
              .font(.system(size: 11))
              .foregroundStyle(.tertiary)
          }
        }
      }
      VStack(alignment: .leading, spacing: 10) {
        content()
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

/// Signature Raycast / Craft studio header card with soft category gradient wash,
/// tool identity, live status badges, and optional mode/command controls.
struct ToolStageHeader<Badges: View, Controls: View>: View {
  let metadata: ToolMetadata
  @ViewBuilder var badges: () -> Badges
  @ViewBuilder var controls: () -> Controls
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    let dark = colorScheme == .dark
    let shape = RoundedRectangle(cornerRadius: WorkspaceMetrics.cornerRadius, style: .continuous)
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 12) {
        ToolIconTile(symbol: metadata.symbol, tint: metadata.category.tint, size: 36, emphasized: true)
        VStack(alignment: .leading, spacing: 2) {
          Text(metadata.name)
            .font(.system(size: 14.5, weight: .semibold))
            .lineLimit(1)
          Text(metadata.summary)
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        Spacer(minLength: 8)
        badges()
      }
      .padding(.horizontal, 14).padding(.vertical, 11)
      .background {
        LinearGradient(
          colors: [
            metadata.category.tint.opacity(dark ? 0.16 : 0.08),
            Color.clear,
          ],
          startPoint: .leading,
          endPoint: .trailing
        )
      }

      controls()
    }
    .background(Color(nsColor: .workspaceCard))
    .clipShape(shape)
    .overlay {
      shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.3 : dark ? 0.1 : 0.08), lineWidth: 1)
        .allowsHitTesting(false)
    }
  }
}

extension ToolStageHeader where Controls == EmptyView {
  init(metadata: ToolMetadata, @ViewBuilder badges: @escaping () -> Badges) {
    self.metadata = metadata
    self.badges = badges
    self.controls = { EmptyView() }
  }
}

extension ToolStageHeader where Badges == EmptyView, Controls == EmptyView {
  init(metadata: ToolMetadata) {
    self.metadata = metadata
    self.badges = { EmptyView() }
    self.controls = { EmptyView() }
  }
}

/// Elevated subtle container reserved strictly for focal visual showcase elements.
struct StudioHeroCard<Content: View>: View {
  @ViewBuilder var content: () -> Content
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var contrast
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      content()
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .strokeBorder(.primary.opacity(contrast == .increased ? 0.28 : colorScheme == .dark ? 0.1 : 0.07), lineWidth: 0.75)
        .allowsHitTesting(false)
    }
  }
}

/// Compact amber banner shown when input or options changed after the previous run.
struct StaleResultBanner: View {
  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "exclamationmark.arrow.trianglehead.counterclockwise")
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(.orange)
      Text(L10n.tr("The previous result is shown below. The current input has not finished processing."))
        .font(.system(size: 11.5))
        .foregroundStyle(.primary.opacity(0.85))
        .lineLimit(2)
      Spacer(minLength: 4)
      Text("⌘↩︎")
        .font(.system(size: 10, weight: .medium, design: .monospaced))
        .foregroundStyle(.orange)
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
    .padding(.horizontal, 12).padding(.vertical, 8)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.orange.opacity(0.08))
    .overlay(alignment: .bottom) { Divider().opacity(0.5) }
  }
}

/// Horizontal wrapping layout for compact preset chips and tags.
struct FlowLayout: Layout {
  var spacing: CGFloat = 6
  var rowSpacing: CGFloat = 6
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let maxWidth = proposal.width ?? .greatestFiniteMagnitude
    var x: CGFloat = 0
    var y: CGFloat = 0
    var rowHeight: CGFloat = 0
    for view in subviews {
      let size = view.sizeThatFits(.unspecified)
      if x > 0 && x + size.width > maxWidth {
        x = 0
        y += rowHeight + rowSpacing
        rowHeight = 0
      }
      x += size.width + spacing
      rowHeight = max(rowHeight, size.height)
    }
    return CGSize(width: proposal.width ?? x, height: y + rowHeight)
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var x = bounds.minX
    var y = bounds.minY
    var rowHeight: CGFloat = 0
    for view in subviews {
      let size = view.sizeThatFits(.unspecified)
      if x > bounds.minX && x + size.width > bounds.maxX {
        x = bounds.minX
        y += rowHeight + rowSpacing
        rowHeight = 0
      }
      view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
      x += size.width + spacing
      rowHeight = max(rowHeight, size.height)
    }
  }
}

struct PresetChipItem: Identifiable {
  let id: String
  let title: String
  var monospaced: Bool = false
  var tint: Color? = nil
  var active: Bool = false
  let action: () -> Void
}

/// Quiet native preset chips that fit cleanly inside grouped workbench cards.
struct PresetChipBar: View {
  let items: [PresetChipItem]
  var body: some View {
    FlowLayout(spacing: 6, rowSpacing: 6) {
      ForEach(items) { item in
        PresetChipButton(item: item)
      }
    }
  }
}

private struct PresetChipButton: View {
  let item: PresetChipItem
  @State private var hovering = false
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
    Button(action: item.action) {
      HStack(spacing: 5) {
        if let tint = item.tint {
          Circle().fill(tint).frame(width: 6, height: 6)
        }
        Text(item.title)
          .font(item.monospaced ? .system(size: 11.5, weight: .medium, design: .monospaced) : .system(size: 11.5, weight: .medium))
          .foregroundStyle(item.active ? Color.accentColor : .primary.opacity(0.88))
      }
      .padding(.horizontal, 9).padding(.vertical, 4)
      .frame(minHeight: 26)
      .background(
        shape.fill(item.active ? Color.accentColor.opacity(0.14) : .primary.opacity(hovering ? 0.08 : colorScheme == .dark ? 0.05 : 0.04))
      )
      .overlay {
        shape.strokeBorder(item.active ? Color.accentColor.opacity(0.45) : .primary.opacity(hovering ? 0.16 : 0.09), lineWidth: 0.75)
      }
    }
    .buttonStyle(TactileCardButtonStyle(cornerRadius: 6, pressScale: 0.96))
    .animation(StudioMotion.snappy(reduceMotion), value: hovering)
    .onHover { hovering = $0 }
  }
}

/// Structured key-value inspector table with per-row hover, semantic badges, and animated copy confirmation.
struct ResultKeyValueTable: View {
  let rows: [ResultRow]
  let report: ResultReport?
  let toolID: String
  let fontSize: CGFloat
  let isCurrent: Bool
  let onCopied: () -> Void

  var body: some View {
    ScrollView {
      LazyVStack(spacing: 0) {
        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
          ResultKeyValueRow(
            row: row, index: index, report: report, toolID: toolID,
            fontSize: fontSize, isCurrent: isCurrent, onCopied: onCopied
          )
          if index < rows.count - 1 {
            Divider().opacity(0.45)
          }
        }
      }
    }
  }
}

private struct ResultKeyValueRow: View {
  let row: ResultRow
  let index: Int
  let report: ResultReport?
  let toolID: String
  let fontSize: CGFloat
  let isCurrent: Bool
  let onCopied: () -> Void

  private var tint: Color {
    if toolID == "contrast" {
      return row.value == L10n.tr("Pass") ? .green : row.value == L10n.tr("Failed") ? .red : .secondary
    }
    if toolID == "jwt", row.label != L10n.tr("Signature") { return .secondary }
    if report?.state == "failure" { return .red }
    if row.label.hasPrefix("+ ") { return .green }
    if row.label.hasPrefix("− ") { return .red }
    if row.label.hasPrefix("~ ") { return .orange }
    return .secondary
  }

  private var isContrastBadge: Bool {
    toolID == "contrast" && (row.value == L10n.tr("Pass") || row.value == L10n.tr("Failed"))
  }

  private var displayValue: String {
    if row.value.isEmpty { return L10n.tr("(Empty value)") }
    if report != nil && row.value.count > 1200 {
      return String(row.value.prefix(1200)) + L10n.tr("\n…(Copy or export for the full content)")
    }
    return row.value
  }

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      Text(row.label)
        .font(.system(size: max(11, fontSize - 1), weight: .medium, design: .monospaced))
        .foregroundStyle(tint)
        .frame(minWidth: 116, maxWidth: 164, alignment: .leading)
        .textSelection(.enabled)

      Group {
        if isContrastBadge {
          let passed = row.value == L10n.tr("Pass")
          HStack(spacing: 5) {
            Image(systemName: passed ? "checkmark.circle.fill" : "xmark.circle.fill")
              .font(.system(size: 11))
            Text(row.value)
              .font(.system(size: 11.5, weight: .semibold))
          }
          .foregroundStyle(passed ? Color.green : Color.red)
          .padding(.horizontal, 8).padding(.vertical, 3)
          .background((passed ? Color.green : Color.red).opacity(0.12), in: Capsule())
          .frame(maxWidth: .infinity, alignment: .leading)
        } else {
          HighlightedText(
            text: displayValue,
            language: report == nil ? .automatic : .plain,
            fontSize: fontSize
          )
          .foregroundStyle(row.value.isEmpty ? .tertiary : .primary)
          .textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }

      InlineCopyIconButton(value: row.value, label: row.label, isCurrent: isCurrent, onCopied: onCopied)
    }
    .padding(.horizontal, 14).padding(.vertical, 10)
    .background(rowBackground)
  }

  private var rowBackground: Color {
    if report != nil && tint != .secondary {
      return tint.opacity(0.04)
    }
    return index.isMultiple(of: 2) ? .clear : .primary.opacity(0.015)
  }
}

private struct InlineCopyIconButton: View {
  let value: String
  let label: String
  let isCurrent: Bool
  let onCopied: () -> Void
  @State private var hovering = false
  @State private var justCopied = false
  @State private var copyTask: Task<Void, Never>?

  var body: some View {
    Button {
      guard Clipboard.copy(value) else { return }
      onCopied()
      justCopied = true
      copyTask?.cancel()
      copyTask = Task {
        try? await Task.sleep(for: .seconds(1.2))
        guard !Task.isCancelled else { return }
        justCopied = false
      }
    } label: {
      Image(systemName: justCopied ? "checkmark" : "doc.on.doc")
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(justCopied ? Color.green : .secondary)
        .contentTransition(.symbolEffect(.replace))
        .symbolEffect(.bounce, value: justCopied)
        .frame(width: 24, height: 24)
        .background(
          RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(justCopied ? Color.green.opacity(0.12) : hovering ? .primary.opacity(0.06) : .clear)
        )
    }
    .buttonStyle(.plain)
    .disabled(!isCurrent)
    .opacity(justCopied ? 1 : hovering ? 0.95 : 0.42)
    .onHover { hovering = $0 }
    .onDisappear { copyTask?.cancel() }
    .help(L10n.tr("Copy ") + label)
    .accessibilityLabel(L10n.tr("Copy ") + label)
  }
}

/// Line-level diff presentation with full-width tinted additions/deletions and gutter indicators.
struct TextDiffResultView: View {
  let text: String
  let fontSize: CGFloat
  var body: some View {
    ScrollView([.vertical, .horizontal]) {
      LazyVStack(alignment: .leading, spacing: 0) {
        ForEach(Array(text.components(separatedBy: "\n").enumerated()), id: \.offset) { _, line in
          let added = line.hasPrefix("+ ")
          let removed = line.hasPrefix("− ")
          let marker = added ? "+" : removed ? "−" : " "
          let bodyText = (added || removed) ? String(line.dropFirst(2)) : line
          HStack(alignment: .top, spacing: 8) {
            Text(marker)
              .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
              .foregroundStyle(added ? Color.green : removed ? Color.red : Color.secondary.opacity(0.6))
              .frame(width: 14, alignment: .center)
            Text(bodyText.isEmpty ? " " : bodyText)
              .font(.system(size: fontSize, design: .monospaced))
              .foregroundStyle(added ? Color.green : removed ? Color.red : Color.primary)
              .textSelection(.enabled)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(.horizontal, 12).padding(.vertical, 2.5)
          .background(added ? Color.green.opacity(0.09) : removed ? Color.red.opacity(0.09) : Color.clear)
        }
      }.padding(.vertical, 8)
    }
  }
}

/// Compact pill comparing input byte size vs output artifact byte size.
struct ImageSizeComparisonBadge: View {
  let originalBytes: Int
  let outputBytes: Int
  var body: some View {
    let delta = outputBytes - originalBytes
    let percent = originalBytes > 0 ? Int((Double(delta) / Double(originalBytes) * 100).rounded()) : 0
    let smaller = delta < 0
    HStack(spacing: 6) {
      Text(ByteCountFormatter.string(fromByteCount: Int64(originalBytes), countStyle: .file))
        .foregroundStyle(.secondary)
      Image(systemName: "arrow.right")
        .font(.system(size: 9.5, weight: .semibold))
        .foregroundStyle(.tertiary)
      Text(ByteCountFormatter.string(fromByteCount: Int64(outputBytes), countStyle: .file))
        .fontWeight(.medium)
      if originalBytes > 0 && delta != 0 {
        Text(percent > 0 ? "+\(percent)%" : "\(percent)%")
          .fontWeight(.semibold)
          .foregroundStyle(smaller ? Color.green : Color.orange)
      }
    }
    .font(.system(size: 11, design: .monospaced))
    .monospacedDigit()
    .padding(.horizontal, 10).padding(.vertical, 4)
    .background(.primary.opacity(0.045), in: Capsule())
    .overlay { Capsule().strokeBorder(.primary.opacity(0.08), lineWidth: 0.5) }
  }
}

/// Subtle hairline divider used inside pane headers before destructive actions.
struct ToolPaneDivider: View {
  var body: some View {
    Rectangle()
      .fill(.separator.opacity(0.6))
      .frame(width: 1, height: 14)
      .padding(.horizontal, 2)
  }
}
