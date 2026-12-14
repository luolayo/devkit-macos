import SwiftUI

enum StudioMotion {
    static func spring(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.78)
    }

    static func snappy(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.84)
    }

    static func bouncy(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.64)
    }

    static func gentle(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.2)
    }
}

struct SlidingPillOption<ID: Hashable & Sendable>: Identifiable, Sendable {
    let id: ID
    let title: String
    let symbol: String?
    let tint: Color?

    init(id: ID, title: String, symbol: String? = nil, tint: Color? = nil) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.tint = tint
    }
}

struct SlidingPillBar<ID: Hashable & Sendable>: View {
    let options: [SlidingPillOption<ID>]
    let selection: ID
    var scrollable: Bool = false
    var compact: Bool = false
    let onSelect: (ID) -> Void

    @Namespace private var pillNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredID: ID?

    init(
        options: [SlidingPillOption<ID>],
        selection: Binding<ID>,
        scrollable: Bool = false,
        compact: Bool = false
    ) {
        self.options = options
        self.selection = selection.wrappedValue
        self.scrollable = scrollable
        self.compact = compact
        self.onSelect = { selection.wrappedValue = $0 }
    }

    init(
        options: [SlidingPillOption<ID>],
        selection: ID,
        scrollable: Bool = false,
        compact: Bool = false,
        onSelect: @escaping (ID) -> Void
    ) {
        self.options = options
        self.selection = selection
        self.scrollable = scrollable
        self.compact = compact
        self.onSelect = onSelect
    }

    var body: some View {
        Group {
            if scrollable {
                ScrollView(.horizontal, showsIndicators: false) {
                    pillStrip
                }
            } else {
                pillStrip
            }
        }
    }

    private var pillStrip: some View {
        HStack(spacing: 3) {
            ForEach(options) { option in
                let active = option.id == selection
                let hovered = option.id == hoveredID
                let accent = option.tint ?? Color.accentColor

                Button {
                    withAnimation(StudioMotion.snappy(reduceMotion)) {
                        onSelect(option.id)
                    }
                } label: {
                    HStack(spacing: compact ? 4 : 5) {
                        if let symbol = option.symbol {
                            Image(systemName: symbol)
                                .font(.system(size: compact ? 10.5 : 11.5, weight: .medium))
                                .foregroundStyle(active ? accent : .secondary)
                        }

                        Text(option.title)
                            .font(.system(size: compact ? 11.5 : 12, weight: active ? .semibold : .medium))
                            .foregroundStyle(active ? Color.primary : Color.secondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, compact ? 9 : 11)
                    .padding(.vertical, compact ? 4 : 5)
                    .background {
                        if active {
                            RoundedRectangle(cornerRadius: compact ? 6 : 7, style: .continuous)
                                .fill(Color(nsColor: .workspaceCard))
                                .overlay {
                                    RoundedRectangle(cornerRadius: compact ? 6 : 7, style: .continuous)
                                        .strokeBorder(accent.opacity(0.32), lineWidth: 0.75)
                                }
                                .matchedGeometryEffect(id: "active-sliding-pill", in: pillNamespace)
                        } else if hovered {
                            RoundedRectangle(cornerRadius: compact ? 6 : 7, style: .continuous)
                                .fill(Color.primary.opacity(0.05))
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: compact ? 6 : 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { isHovered in
                    hoveredID = isHovered ? option.id : (hoveredID == option.id ? nil : hoveredID)
                }
            }
        }
        .padding(3)
        .background {
            RoundedRectangle(cornerRadius: compact ? 9 : 10, style: .continuous)
                .fill(Color(nsColor: .quaternaryLabelColor).opacity(0.14))
                .overlay {
                    RoundedRectangle(cornerRadius: compact ? 9 : 10, style: .continuous)
                        .strokeBorder(Color(nsColor: .separatorColor).opacity(0.42), lineWidth: 0.75)
                }
        }
    }
}

struct TactileCardButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 14
    var pressScale: CGFloat = 0.985

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressScale : 1)
            .brightness(configuration.isPressed ? -0.02 : 0)
            .animation(StudioMotion.snappy(reduceMotion), value: configuration.isPressed)
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

struct StudioCopyToast: View {
    let message: String
    var symbol: String = "checkmark.circle.fill"
    var tint: Color = .green

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)

            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(tint.opacity(0.28), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.14), radius: 12, y: 4)
        }
    }
}

struct StudioAnimatedBadge: View {
    let title: String
    var value: String? = nil
    var symbol: String? = nil
    var tint: Color = .accentColor

    var body: some View {
        HStack(spacing: 5) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(tint)
            }

            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)

            if let value {
                Text(value)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(tint)
                    .contentTransition(.numericText())
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background {
            Capsule(style: .continuous)
                .fill(tint.opacity(0.1))
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(tint.opacity(0.22), lineWidth: 0.75)
                }
        }
    }
}

struct StudioAnimatedMeter: View {
    let fraction: Double
    var tint: Color = .accentColor
    var height: CGFloat = 6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let clamped = min(max(fraction, 0), 1)
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color(nsColor: .quaternaryLabelColor).opacity(0.22))

                Capsule(style: .continuous)
                    .fill(tint.gradient)
                    .frame(width: max(clamped > 0 ? height : 0, proxy.size.width * clamped))
                    .animation(StudioMotion.spring(reduceMotion), value: clamped)
            }
        }
        .frame(height: height)
    }
}
