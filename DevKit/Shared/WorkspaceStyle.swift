import DevKitCore
import SwiftUI

enum WorkspaceMetrics {
  static let sidebarWidth: CGFloat = 240
  static let inset: CGFloat = 10
  static let paneGap: CGFloat = 10
  static let cornerRadius: CGFloat = 11
  static let paneHeaderHeight: CGFloat = 36
  static let paneFooterHeight: CGFloat = 26
}

enum WorkspaceMotion {
  static func layout(reduceMotion: Bool) -> Animation? {
    reduceMotion ? nil : .smooth(duration: 0.26, extraBounce: 0)
  }
}

/// Count and disclosure keep separate, fixed slots, including while hovering.
struct SidebarSectionHeader: View {
  let title: String
  let symbol: String
  let tint: Color
  let count: Int
  @Binding var expanded: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hovering = false
  var body: some View {
    Button {
      withAnimation(WorkspaceMotion.layout(reduceMotion: reduceMotion)) { expanded.toggle() }
    } label: {
      HStack(spacing: 6) {
        Image(systemName: symbol).foregroundStyle(tint).frame(width: 16)
        Text(title).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 4)
        Text("\(count)").monospacedDigit().frame(width: 22, alignment: .trailing)
        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
          .rotationEffect(.degrees(expanded ? 90 : 0)).frame(width: 12, height: 16)
          .opacity(hovering ? 1 : 0.5)
      }
      .font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
      .padding(.trailing, 10).frame(minHeight: 26).contentShape(Rectangle())
    }
    .buttonStyle(.plain).padding(.top, 8).padding(.bottom, 2)
    .onHover { hovering = $0 }
    .accessibilityLabel(L10n.tr("\(title), tools: \(count)"))
    .accessibilityValue(expanded ? L10n.tr("Expanded") : L10n.tr("Collapsed"))
    .accessibilityHint(expanded ? L10n.tr("Collapse Category") : L10n.tr("Expand Category"))
  }
}

extension ToolCategory {
  /// Content-layer identity colour. Used only for small icon glyphs and their
  /// low-opacity tiles, never for selection, which stays on neutral surfaces.
  var tint: Color {
    switch self {
    case .encoding: .blue
    case .structured: .indigo
    case .security: .pink
    case .generators: .orange
    case .text: .teal
    case .numbers: .green
    case .web: .cyan
    case .css: .purple
    case .assets: .mint
    }
  }
}

struct ToolIconTile: View {
  let symbol: String
  var tint: Color = .accentColor
  var size: CGFloat = 24
  var emphasized = false
  @Environment(\.colorScheme) private var colorScheme
  var body: some View {
    Image(systemName: symbol)
      .font(.system(size: size * 0.52, weight: .medium))
      .symbolRenderingMode(.hierarchical)
      .foregroundStyle(tint)
      .frame(width: size, height: size)
      // Dark surfaces need more tint for the tile to read as a shape at all.
      .background(tint.opacity((emphasized ? 0.2 : 0.12) + (colorScheme == .dark ? 0.06 : 0)),
        in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
      .accessibilityHidden(true)
  }
}

/// Right-aligned count with tabular digits and a fixed minimum width.
struct CountBadge: View {
  let count: Int
  var body: some View {
    Text("\(count)").font(.system(size: 10, weight: .medium)).monospacedDigit()
      .foregroundStyle(.secondary).padding(.horizontal, 6).frame(minWidth: 22, minHeight: 16)
      .background(.primary.opacity(0.06), in: Capsule())
  }
}

/// A plain list or card button with quiet hover, press and selection surfaces.
struct HoverSurfaceButtonStyle: ButtonStyle {
  var cornerRadius: CGFloat = 8
  var selected = false
  var resting = 0.0
  var bordered = false
  func makeBody(configuration: Configuration) -> some View {
    HoverSurface(configuration: configuration, style: self)
  }
}
private struct HoverSurface: View {
  let configuration: ButtonStyleConfiguration
  let style: HoverSurfaceButtonStyle
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hovering = false
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous)
    configuration.label
      .background(shape.fill(.primary.opacity(fillOpacity)))
      .overlay {
        if style.bordered {
          shape.strokeBorder(.primary.opacity(hovering ? 0.14 : 0.07), lineWidth: 1)
        }
      }
      .contentShape(shape)
      .onHover { hovering = isEnabled && $0 }
      .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovering)
  }
  private var fillOpacity: Double {
    if configuration.isPressed { return style.resting + 0.11 }
    if style.selected { return 0.1 }
    return style.resting + (hovering ? 0.05 : 0)
  }
}

extension NSColor {
  /// Calm atmospheric base canvas beneath elevated Raycast/Craft cards.
  static let workspaceBase: NSColor = {
    NSColor(name: "workspaceBase") { appearance in
      appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        ? NSColor(srgbRed: 0.082, green: 0.086, blue: 0.098, alpha: 1)
        : NSColor(srgbRed: 0.945, green: 0.950, blue: 0.962, alpha: 1)
    }
  }()
  /// Workspace canvas matches base so elevated cards read with clear depth.
  static let workspaceCanvas: NSColor = {
    NSColor(name: "workspaceCanvas") { appearance in
      appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        ? NSColor(srgbRed: 0.082, green: 0.086, blue: 0.098, alpha: 1)
        : NSColor(srgbRed: 0.945, green: 0.950, blue: 0.962, alpha: 1)
    }
  }()
  /// Pane header & footer surface.
  static let workspaceRibbon: NSColor = {
    NSColor(name: "workspaceRibbon") { appearance in
      appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        ? NSColor(srgbRed: 0.158, green: 0.165, blue: 0.186, alpha: 1)
        : NSColor(srgbRed: 0.980, green: 0.982, blue: 0.988, alpha: 1)
    }
  }()
  /// Crisp elevated card surface.
  static let workspaceCard: NSColor = {
    NSColor(name: "workspaceCard") { appearance in
      appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        ? NSColor(srgbRed: 0.138, green: 0.144, blue: 0.162, alpha: 1)
        : .white
    }
  }()
  /// Surface for pane headers and footers.
  static let workspaceHeaderTint: NSColor = {
    NSColor(name: "workspaceHeaderTint") { appearance in
      appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        ? NSColor(srgbRed: 0.158, green: 0.165, blue: 0.186, alpha: 1)
        : NSColor(srgbRed: 0.980, green: 0.982, blue: 0.988, alpha: 1)
    }
  }()
  /// Subtle surface for focal studio hero cards, chips, and nested code wells.
  static let workspaceSubtleSurface: NSColor = {
    NSColor(name: "workspaceSubtleSurface") { appearance in
      appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        ? NSColor(srgbRed: 0.172, green: 0.180, blue: 0.204, alpha: 1)
        : NSColor(srgbRed: 0.956, green: 0.960, blue: 0.972, alpha: 1)
    }
  }()
}

/// Flat hairline-bordered workbench strip with zero offscreen shadow overhead.
private struct FlushWorkbenchRibbon: ViewModifier {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var contrast
  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
    let dark = colorScheme == .dark
    content
      .background(Color(nsColor: .workspaceCard))
      .clipShape(shape)
      .overlay {
        shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.3 : dark ? 0.1 : 0.08), lineWidth: 1)
          .allowsHitTesting(false)
      }
  }
}

/// Elevates a content pane cleanly via tonal contrast + hairline border (zero live shadow blur overhead).
private struct FloatingPane: ViewModifier {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var contrast
  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: WorkspaceMetrics.cornerRadius, style: .continuous)
    let dark = colorScheme == .dark
    content
      .background(Color(nsColor: .workspaceCard))
      .clipShape(shape)
      .overlay {
        shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.3 : dark ? 0.1 : 0.08), lineWidth: 1)
          .allowsHitTesting(false)
      }
  }
}
/// One behind-window material, as in the stashed chrome, without an opaque fill
/// beneath it or a second glass sheet. The system supplies its appearance/contrast.
private struct SidebarMaterial: NSViewRepresentable {
  func makeNSView(context: Context) -> NSVisualEffectView {
    let view = NSVisualEffectView()
    view.material = .sidebar
    view.blendingMode = .behindWindow
    view.state = .followsWindowActiveState
    return view
  }
  func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

private struct FloatingSidebarPanel: ViewModifier {
  private let inset: CGFloat = 8
  private let radius = WorkspaceMetrics.cornerRadius
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @Environment(\.colorSchemeContrast) private var contrast
  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    content
      // Rows scroll to the panel's bottom edge, so they follow its rounded corners.
      .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: radius, bottomTrailingRadius: radius,
        style: .continuous))
      .background {
        Group {
          if reduceTransparency {
            Color(nsColor: .windowBackgroundColor)
          } else {
            SidebarMaterial()
          }
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.3 : 0.08), lineWidth: 1) }
        // Reach up beneath the toolbar so the traffic lights sit inside the panel.
        .padding(.top, inset).ignoresSafeArea(.container, edges: .top)
      }
      .padding(.horizontal, inset).padding(.bottom, inset)
      .background { Color(nsColor: .workspaceBase).ignoresSafeArea() }
  }
}
extension View {
  func floatingPane() -> some View { modifier(FloatingPane()) }
  func flushWorkbenchRibbon() -> some View { modifier(FlushWorkbenchRibbon()) }
  func floatingSidebarPanel() -> some View { modifier(FloatingSidebarPanel()) }
}

extension View {
  /// Every pane's action row shares one height and inset, so the editors below
  /// start on the same line in the comparison view.
  func paneActionRow() -> some View {
    padding(.horizontal, 14).frame(height: WorkspaceMetrics.paneHeaderHeight)
  }
}

/// Quiet native desktop control style for pane header actions.
struct PaneHeaderButtonStyle: ButtonStyle {
  var highlighted = false
  var destructive = false
  func makeBody(configuration: Configuration) -> some View {
    PaneHeaderButton(configuration: configuration, highlighted: highlighted, destructive: destructive)
  }
}
private struct PaneHeaderButton: View {
  let configuration: ButtonStyleConfiguration
  let highlighted: Bool
  let destructive: Bool
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hovering = false
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
    configuration.label
      .font(.system(size: 11.5, weight: .medium))
      .foregroundStyle(foreground)
      .padding(.horizontal, 7).padding(.vertical, 4)
      .background(shape.fill(background))
      .contentShape(shape)
      .onHover { hovering = isEnabled && $0 }
      .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: hovering)
  }
  private var foreground: Color {
    if !isEnabled { return .secondary.opacity(0.45) }
    if highlighted { return .accentColor }
    if destructive && hovering { return .red }
    return hovering ? .primary : .secondary
  }
  private var background: Color {
    if configuration.isPressed { return .primary.opacity(0.12) }
    if highlighted { return .accentColor.opacity(hovering ? 0.16 : 0.12) }
    if destructive && hovering { return .red.opacity(0.1) }
    if hovering { return .primary.opacity(0.07) }
    return .clear
  }
}

/// Title and actions share one fixed-height header. Narrow panes use icon buttons.
struct PaneActions<Content: View>: View {
  var title: String = ""
  var role: WorkspacePane = .input
  var symbol: String? = nil
  var format: String? = nil
  @ViewBuilder let content: () -> Content
  private var resolvedSymbol: String {
    symbol ?? (role == .output ? "doc.text" : role == .secondary ? "doc.on.doc" : "square.and.pencil")
  }
  var body: some View {
    ViewThatFits(in: .horizontal) {
      row(compact: false).labelStyle(.titleAndIcon)
      row(compact: true).labelStyle(.iconOnly)
    }
    .buttonStyle(PaneHeaderButtonStyle())
    .paneActionRow()
    .background(Color(nsColor: .workspaceRibbon))
    .overlay(alignment: .bottom) { Divider().opacity(0.6) }
  }
  private func row(compact: Bool) -> some View {
    HStack(spacing: 6) {
      Image(systemName: resolvedSymbol)
        .font(.system(size: 11.5, weight: .medium))
        .foregroundStyle(.secondary)
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
      Text(title).font(.system(size: 12, weight: .semibold)).lineLimit(1).fixedSize()
      if let format, !compact {
        Text(format).font(.system(size: 9.5, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
          .padding(.horizontal, 5).padding(.vertical, 2)
          .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
          .fixedSize()
      }
      if role == .output {
        Image(systemName: "lock").font(.system(size: 9.5)).foregroundStyle(.tertiary)
          .help(L10n.tr("Read-Only")).accessibilityLabel(L10n.tr("Read-Only"))
      }
      Spacer(minLength: 6)
      content().fixedSize()
    }
  }
}

/// Consistent 28pt bottom status bar aligned across editor and non-editor result panes.
struct PaneFooterBar<Leading: View, Trailing: View>: View {
  @ViewBuilder var leading: () -> Leading
  @ViewBuilder var trailing: () -> Trailing
  var body: some View {
    HStack(spacing: 8) {
      leading()
      Spacer(minLength: 8)
      trailing()
    }
    .font(.system(size: 10.5))
    .foregroundStyle(.secondary)
    .padding(.horizontal, 14)
    .frame(height: WorkspaceMetrics.paneFooterHeight)
    .background(Color(nsColor: .workspaceRibbon))
    .overlay(alignment: .top) { Divider().opacity(0.55) }
  }
}

struct PaneStatus {
  let title: String
  let symbol: String
  let tint: Color
  var detail: String? = nil
  var elapsed: String? = nil
}

struct PaneStatusLabel: View {
  let status: PaneStatus
  @State private var detailsPresented = false
  var body: some View {
    HStack(spacing: 8) {
      if let detail = status.detail {
        Button { detailsPresented.toggle() } label: {
          Label(status.title, systemImage: status.symbol).lineLimit(1)
        }.buttonStyle(.plain).foregroundStyle(status.tint).help(detail)
          .popover(isPresented: $detailsPresented) {
            ScrollView { Text(detail).font(.body).foregroundStyle(.primary).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(16) }
              .frame(width: 340, height: 180)
          }
      } else {
        Label(status.title, systemImage: status.symbol).foregroundStyle(status.tint).lineLimit(1)
      }
      if let elapsed = status.elapsed { Text(elapsed).monospacedDigit().foregroundStyle(.secondary) }
    }
  }
}

struct WorkspaceEmptyState<Actions: View>: View {
  let title: String
  let detail: String
  let symbol: String
  var tint: Color = .blue
  @ViewBuilder var actions: () -> Actions
  var body: some View {
    VStack(spacing: 10) {
      ToolIconTile(symbol: symbol, tint: tint, size: 36).padding(.bottom, 2).allowsHitTesting(false)
      Text(title).font(.system(size: 13.5, weight: .medium)).allowsHitTesting(false)
      Text(detail).font(.system(size: 12)).foregroundStyle(.secondary)
        .multilineTextAlignment(.center).frame(maxWidth: 300).allowsHitTesting(false)
      actions().font(.system(size: 12)).buttonStyle(.bordered).controlSize(.regular)
        .padding(.top, 4)
    }.padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

/// Run time worth showing: short runs are dominated by worker start-up, so they
/// are omitted rather than presented as the tool's own cost.
func elapsedLabel(_ seconds: Double) -> String? {
  guard seconds >= 0.25 else { return nil }
  return seconds < 1 ? String(format: "%.0f ms", seconds * 1000) : String(format: "%.1f s", seconds)
}

extension EnvironmentValues {
  /// False for tools kept alive in the background, so only the visible tool
  /// contributes items to the shared window toolbar.
  @Entry var workspaceActive = true
}

struct WorkspaceSegments<Value: Hashable>: View {
  let items: [(String, Value)]
  @Binding var selection: Value
  var symbols: [Value: String] = [:]
  /// In a window toolbar the system supplies the glass and sizing; adding a small
  /// control size or another glass capsule nests a cramped control inside the item.
  var inToolbar = false
  /// View switchers show symbols only (as Finder's view modes do); titles remain
  /// the accessibility labels.
  var iconOnly = false
  @ViewBuilder var body: some View {
    if inToolbar {
      nativePicker.fixedSize()
    } else {
      Group {
        HStack(spacing: 4) {
          ForEach(items.indices, id: \.self) { index in
            Button { selection = items[index].1 } label: {
              itemLabel(at: index).padding(.horizontal, 3)
            }
            .modifier(GlassSelectionStyle(selected: selection == items[index].1))
            .accessibilityLabel(items[index].0)
            .accessibilityAddTraits(selection == items[index].1 ? .isSelected : [])
          }
        }.buttonBorderShape(.capsule).controlSize(.small).fixedSize()
          .onMoveCommand { direction in
            guard let current = items.firstIndex(where: { $0.1 == selection }) else { return }
            let step = direction == .left ? -1 : direction == .right ? 1 : 0
            let next = current + step
            if items.indices.contains(next) { selection = items[next].1 }
          }
      }
    }
  }
  private var nativePicker: some View {
    Picker(L10n.tr("Switch"), selection: $selection) {
      ForEach(items.indices, id: \.self) { index in
        itemLabel(at: index).tag(items[index].1)
      }
    }
    .labelsHidden().pickerStyle(.segmented)
  }
  @ViewBuilder private func itemLabel(at index: Int) -> some View {
    if let symbol = symbols[items[index].1] {
      if iconOnly {
        Label(items[index].0, systemImage: symbol).labelStyle(.iconOnly).help(items[index].0)
      } else {
        Label(items[index].0, systemImage: symbol).labelStyle(.titleAndIcon)
      }
    } else { Text(items[index].0) }
  }
}
private struct GlassSelectionStyle: ViewModifier {
  let selected: Bool
  func body(content: Content) -> some View {
    if selected {
      content.buttonStyle(.borderedProminent)
    } else {
      content.buttonStyle(.bordered)
    }
  }
}

enum DetachedWorkspacePane: String {
  case input, secondary, output, comparison
  var title: String {
    switch self {
    case .input: L10n.tr("Input")
    case .secondary: L10n.tr("Second Input")
    case .output: L10n.tr("Result")
    case .comparison: L10n.tr("Comparison")
    }
  }
}

/// Mount only visible panes. EditorViewState restores cursor/scroll positions
/// without retaining hidden native editors, image buffers, or web renderers.
struct WorkspacePaneDeck<Pane: View, Actions: View>: View {
  let roles: [WorkspacePane]
  let visible: [WorkspacePane]
  var titles: [WorkspacePane: String] = [:]
  var symbols: [WorkspacePane: String] = [:]
  var formats: [WorkspacePane: String] = [:]
  var initialFraction: CGFloat = 0.5
  @ViewBuilder let actions: (WorkspacePane) -> Actions
  @ViewBuilder let pane: (WorkspacePane) -> Pane
  @State private var fraction: CGFloat
  @State private var dragStart: CGFloat?
  @State private var hovering = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  init(
    roles: [WorkspacePane], visible: [WorkspacePane],
    titles: [WorkspacePane: String] = [:], symbols: [WorkspacePane: String] = [:],
    formats: [WorkspacePane: String] = [:], initialFraction: CGFloat = 0.5,
    @ViewBuilder actions: @escaping (WorkspacePane) -> Actions,
    @ViewBuilder pane: @escaping (WorkspacePane) -> Pane
  ) {
    self.roles = roles; self.visible = visible; self.titles = titles; self.symbols = symbols
    self.formats = formats; self.initialFraction = initialFraction
    self.actions = actions; self.pane = pane
    _fraction = State(initialValue: initialFraction)
  }
  var body: some View {
    GeometryReader { bounds in
      let split = visible.count == 2
      let gap = WorkspaceMetrics.paneGap
      let space = max(0, bounds.size.width - gap)
      let left = min(
        max(space * fraction, min(320, space * 0.4)), max(0, space - min(320, space * 0.4)))
      ZStack(alignment: .topLeading) {
        ForEach(visible) { role in
          let second = split && visible.last == role
          VStack(alignment: .leading, spacing: 0) {
            PaneActions(title: titles[role] ?? role.rawValue, role: role, symbol: symbols[role], format: formats[role]) { actions(role) }
            pane(role).frame(maxWidth: .infinity, maxHeight: .infinity)
          }
            .frame(
              width: split ? (second ? space - left : left) : bounds.size.width,
              height: bounds.size.height, alignment: .topLeading
            )
            .floatingPane()
            .offset(x: second ? left + gap : 0)
            .accessibilityElement(children: .contain)
        }
        if split {
          Rectangle().fill(.clear).frame(width: gap, height: bounds.size.height)
            .overlay {
              Capsule()
                .fill(hovering || dragStart != nil ? Color.accentColor.opacity(0.85) : .secondary.opacity(0.24))
                .frame(width: 3.5, height: hovering || dragStart != nil ? 44 : 28)
            }
            .contentShape(Rectangle()).offset(x: left)
            .onHover { inside in
              guard inside != hovering else { return }
              hovering = inside
              if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
            }
            .gesture(
              DragGesture(minimumDistance: 1).onChanged { value in
                if dragStart == nil { dragStart = left }
                fraction = min(
                  max(((dragStart ?? left) + value.translation.width) / max(space, 1), 0.25), 0.75)
              }.onEnded { _ in dragStart = nil }
            )
            .onTapGesture(count: 2) {
              withAnimation(WorkspaceMotion.layout(reduceMotion: reduceMotion)) { fraction = initialFraction }
            }
            .accessibilityLabel(L10n.tr("Adjust comparison pane widths"))
            .accessibilityAdjustableAction { direction in
              withAnimation(WorkspaceMotion.layout(reduceMotion: reduceMotion)) {
                fraction = min(max(fraction + (direction == .increment ? 0.05 : -0.05), 0.25), 0.75)
              }
            }
        }
      }.frame(width: bounds.size.width, height: bounds.size.height, alignment: .topLeading)
        .animation(WorkspaceMotion.layout(reduceMotion: reduceMotion), value: visible)
    }
    .onChange(of: visible) { _, _ in
      if hovering {
        NSCursor.pop()
        hovering = false
      }
    }
    .onDisappear {
      if hovering {
        NSCursor.pop()
        hovering = false
      }
    }
  }
}
