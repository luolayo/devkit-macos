import DevKitCore
import SwiftUI

/// Purpose-built input pane for image tools, QR scanning, Data URL encoding, and streaming file checksums.
struct MediaFileInputPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @State private var isDropTargeted = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var form: ToolPresentation { session.presentation }
  private var fields: [OptionField<T.Options>] {
    session.visibleFields.filter { $0.id != primaryToolField(T.self)?.id }
  }

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          dropStage
          if !fields.isEmpty {
            WorkbenchSection(title: L10n.tr("Parameters")) {
              mediaFields
            }
          }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .topLeading)
      }
    }
    .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
      guard let provider = providers.first else { return false }
      _ = provider.loadObject(ofClass: URL.self) { url, _ in
        if let url { Task { @MainActor in session.loadFile(url) } }
      }
      return true
    }
  }

  @ViewBuilder private var dropStage: some View {
    let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
    if let data = session.input.file {
      VStack(alignment: .leading, spacing: 12) {
        if form.isImage {
          ZStack {
            CheckerboardBackground(tileSize: 10)
            RasterImagePreview(data: data, pixelated: session.metadata.id == "qr-code")
              .padding(14)
          }
          .frame(maxWidth: .infinity)
          .frame(height: 220)
          .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
          .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .strokeBorder(isDropTargeted ? Color.accentColor : .primary.opacity(0.1), lineWidth: isDropTargeted ? 2 : 0.75)
          }
        } else {
          HStack(spacing: 14) {
            ToolIconTile(symbol: "doc.fill", tint: session.metadata.category.tint, size: 44)
            VStack(alignment: .leading, spacing: 3) {
              Text(session.input.fileName ?? L10n.tr("File"))
                .font(.system(size: 13.5, weight: .semibold))
                .lineLimit(1)
                .textSelection(.enabled)
              Text(ByteCountFormatter.string(
                fromByteCount: session.checksumURL != nil ? session.checksumFileSize : Int64(data.count),
                countStyle: .file
              ))
              .font(.system(size: 11.5, design: .monospaced))
              .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
          }
          .padding(14)
          .background(Color(nsColor: .workspaceSubtleSurface), in: shape)
          .overlay {
            shape.strokeBorder(isDropTargeted ? Color.accentColor : .primary.opacity(0.08), lineWidth: isDropTargeted ? 2 : 0.75)
          }
        }

        HStack(spacing: 8) {
          if form.isImage {
            Text(session.input.fileName ?? L10n.tr("Image"))
              .font(.system(size: 12, weight: .medium))
              .lineLimit(1)
            Text("·").foregroundStyle(.tertiary)
            Text(ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file))
              .font(.system(size: 11.5, design: .monospaced))
              .foregroundStyle(.secondary)
          }
          Spacer()
          Button { session.chooseFile() } label: {
            Label(form.isImage ? L10n.tr("Replace Image…") : L10n.tr("Replace File…"),
              systemImage: form.isImage ? "photo" : "folder")
          }
          .buttonStyle(.bordered)
          .controlSize(.small)
        }
      }
    } else {
      VStack(spacing: 12) {
        ToolIconTile(
          symbol: form.isImage ? "photo.badge.plus" : "doc.badge.plus",
          tint: session.metadata.category.tint,
          size: 42
        )
        Text(form.isImage ? L10n.tr("Drop an image or choose one") : L10n.tr("Drop a file or choose one"))
          .font(.system(size: 13, weight: .medium))
          .foregroundStyle(.secondary)
        HStack(spacing: 8) {
          Button { session.chooseFile() } label: {
            Label(form.isImage ? L10n.tr("Choose Image…") : L10n.tr("Choose File…"),
              systemImage: form.isImage ? "photo" : "folder")
          }
          .buttonStyle(.bordered)
          if form.isImage {
            Button { session.paste() } label: {
              Label(L10n.tr("Paste Image"), systemImage: "doc.on.clipboard")
            }
            .buttonStyle(.bordered)
          }
        }
      }
      .frame(maxWidth: .infinity)
      .padding(.vertical, 40)
      .background(
        isDropTargeted ? Color.accentColor.opacity(0.06) : Color(nsColor: .workspaceSubtleSurface),
        in: shape
      )
      .overlay {
        shape.strokeBorder(
          isDropTargeted ? Color.accentColor : .primary.opacity(0.14),
          style: StrokeStyle(lineWidth: isDropTargeted ? 2 : 1, dash: [6, 4])
        )
      }
      .scaleEffect(isDropTargeted && !reduceMotion ? 1.015 : 1)
      .animation(StudioMotion.snappy(reduceMotion), value: isDropTargeted)
    }
  }

  @ViewBuilder private var mediaFields: some View {
    if session.metadata.id == "image-resize",
      let widthField = fields.first(where: { $0.id == "width" }),
      let heightField = fields.first(where: { $0.id == "height" }) {
      let remaining = fields.filter { $0.id != "width" && $0.id != "height" }
      HStack(spacing: 12) {
        numericBox(widthField)
        Image(systemName: "multiply")
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(.tertiary)
          .padding(.top, 16)
        numericBox(heightField)
      }
      if !remaining.isEmpty {
        ToolParameterFields(options: $session.options, fields: remaining)
      }
    } else {
      ForEach(fields) { field in
        if field.id == "quality", case .integer(let range) = field.kind {
          let valueBinding = Binding(
            get: { Double(Int(field.read(session.options)) ?? range.lowerBound) },
            set: { field.write(&session.options, String(Int($0.rounded()))) }
          )
          ToolFormRow(title: field.label) {
            HStack(spacing: 10) {
              Slider(value: valueBinding, in: Double(range.lowerBound)...Double(range.upperBound), step: 1)
              Text("\(Int(valueBinding.wrappedValue))%")
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .monospacedDigit()
                .contentTransition(.numericText())
                .frame(width: 40, alignment: .trailing)
            }
          }
        } else if ["algorithm", "mode", "format"].contains(field.id), case .choice(let choices) = field.kind, choices.count <= 4 {
          let binding = Binding(get: { field.read(session.options) }, set: { field.write(&session.options, $0) })
          ToolFormRow(title: field.label) {
            SlidingPillBar(
              options: choices.map {
                SlidingPillOption(id: $0, title: ToolOptionLabels.title($0), tint: session.metadata.category.tint)
              },
              selection: binding,
              compact: true
            )
          }
        } else {
          ToolParameterFields(options: $session.options, fields: [field])
        }
      }
    }
  }

  private func numericBox(_ field: OptionField<T.Options>) -> some View {
    let binding = Binding(
      get: { Int(field.read(session.options)) ?? 800 },
      set: { field.write(&session.options, String($0)) }
    )
    return VStack(alignment: .leading, spacing: 4) {
      Text(field.label).font(.system(size: 11.5)).foregroundStyle(.secondary)
      HStack(spacing: 6) {
        TextField(field.label, value: binding, format: .number.grouping(.never))
          .textFieldStyle(.roundedBorder)
          .font(.system(size: 13, design: .monospaced))
        if case .integer(let range) = field.kind {
          Stepper(field.label, value: binding, in: range).labelsHidden().fixedSize()
        }
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Upgraded image/artifact preview stage with checkerboard backdrop, byte comparison, and multi-artifact pills.
struct MediaResultPreview<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  let output: ToolOutput
  @Binding var selectedArtifact: Int
  @Namespace private var artifactNamespace
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack(spacing: 12) {
      if output.artifacts.count > 1 {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 6) {
            ForEach(output.artifacts.indices, id: \.self) { index in
              let artifact = output.artifacts[index]
              let active = selectedArtifact == index
              Button {
                withAnimation(StudioMotion.snappy(reduceMotion)) {
                  selectedArtifact = index
                }
              } label: {
                VStack(alignment: .leading, spacing: 2) {
                  Text(artifact.name).font(.system(size: 11.5, weight: active ? .semibold : .medium))
                  Text(ByteCountFormatter.string(fromByteCount: Int64(artifact.data.count), countStyle: .file))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background {
                  if active {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                      .fill(Color.accentColor.opacity(0.14))
                      .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                          .strokeBorder(Color.accentColor.opacity(0.55), lineWidth: 1)
                      }
                      .matchedGeometryEffect(id: "active-media-artifact", in: artifactNamespace)
                  } else {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                      .fill(Color(nsColor: .workspaceSubtleSurface))
                      .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                          .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
                      }
                  }
                }
              }
              .buttonStyle(TactileCardButtonStyle(cornerRadius: 8, pressScale: 0.96))
            }
          }
          .padding(.horizontal, 14).padding(.top, 10)
        }
      }

      if output.artifacts.indices.contains(selectedArtifact) {
        let artifact = output.artifacts[selectedArtifact]
        HStack(spacing: 10) {
          if output.report == nil && !output.text.isEmpty && output.artifacts.count == 1 {
            Text(output.text)
              .font(.system(size: 12, design: .monospaced))
              .foregroundStyle(.secondary)
              .lineLimit(1)
              .textSelection(.enabled)
          }
          Spacer(minLength: 8)
          if let inputBytes = session.input.file?.count, inputBytes > 0,
            ["image-compress", "image-convert", "image-resize"].contains(session.metadata.id) {
            ImageSizeComparisonBadge(originalBytes: inputBytes, outputBytes: artifact.data.count)
          } else {
            Text(artifact.name + " · " + ByteCountFormatter.string(fromByteCount: Int64(artifact.data.count), countStyle: .file))
              .font(.system(size: 11, design: .monospaced))
              .foregroundStyle(.secondary)
          }
        }
        .padding(.horizontal, 16)
        .padding(.top, output.artifacts.count > 1 ? 0 : 12)

        ZStack {
          if session.metadata.id == "qr-code" {
            Color.white
          } else {
            CheckerboardBackground(tileSize: 10)
          }
          RasterImagePreview(data: artifact.data, pixelated: session.metadata.id == "qr-code")
            .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.75)
        }
        .padding([.horizontal, .bottom], 14)
      } else {
        Text(L10n.tr("Save this file using the export menu"))
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
  }
}
