import DevKitCore
import SwiftUI

/// Purpose-built workbench for Timestamp, Date & Time Zones, and Cron tools.
struct TimeWorkbenchInputPane<T: ToolModule>: View {
  @Bindable var session: ToolSession<T>
  @State private var snapshotDate = Date()
  @State private var refreshAngle: Double = 0
  @State private var swapZonesAngle: Double = 0
  @State private var activeCronField = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var fields: [OptionField<T.Options>] {
    session.visibleFields.filter { $0.id != primaryToolField(T.self)?.id }
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        switch session.metadata.id {
        case "timestamp":
          timestampWorkbench
        case "date-time":
          dateTimeWorkbench
        case "cron":
          cronWorkbench
        default:
          EmptyView()
        }
      }
      .padding(20)
      .frame(maxWidth: 660, alignment: .leading)
      .frame(maxWidth: .infinity, alignment: .topLeading)
    }
    .onAppear { snapshotDate = Date() }
  }

  // MARK: - Timestamp

  private var timestampWorkbench: some View {
    let isMillis = session.optionValues["unit"] == "milliseconds"
    let snapshotTimestamp = Dates.timestamp(snapshotDate, milliseconds: isMillis)
    return VStack(alignment: .leading, spacing: 20) {
      StudioHeroCard {
        HStack(spacing: 12) {
          VStack(alignment: .leading, spacing: 3) {
            Text(L10n.tr("Current Time Reference"))
              .font(.system(size: 11, weight: .semibold))
              .foregroundStyle(.secondary)
            Text(snapshotTimestamp)
              .font(.system(size: 19, weight: .semibold, design: .monospaced))
              .monospacedDigit()
              .contentTransition(.numericText())
              .textSelection(.enabled)
            Text(Dates.display(snapshotDate, timeZone: session.inputTimeZone, milliseconds: false))
              .font(.system(size: 11.5))
              .foregroundStyle(.secondary)
          }
          Spacer(minLength: 8)
          Button {
            withAnimation(StudioMotion.spring(reduceMotion)) {
              refreshAngle += 360
              snapshotDate = Date()
            }
          } label: {
            Image(systemName: "arrow.clockwise")
              .rotationEffect(.degrees(refreshAngle))
          }
          .buttonStyle(.bordered)
          .help(L10n.tr("Refresh Current Time"))
          .accessibilityLabel(L10n.tr("Refresh Current Time"))

          Button(L10n.tr("Use Now")) {
            withAnimation(StudioMotion.snappy(reduceMotion)) {
              let now = Date()
              snapshotDate = now
              session.input.text = session.timestampSource == "date"
                ? Dates.iso(now)
                : Dates.timestamp(now, milliseconds: isMillis)
            }
          }
          .buttonStyle(.bordered)
        }
      }

      WorkbenchSection(title: L10n.tr("Input")) {
        SlidingPillBar(
          options: [
            SlidingPillOption(id: "timestamp", title: L10n.tr("Timestamp → Date"), symbol: "clock.arrow.2.circlepath", tint: .green),
            SlidingPillOption(id: "date", title: L10n.tr("Date → Timestamp"), symbol: "calendar", tint: .green),
          ],
          selection: Binding(get: { session.timestampSource }, set: { session.changeTimestampSource($0) }),
          compact: true
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.tr("Input Mode"))

        if session.timestampSource == "date" {
          DateValueControl(title: L10n.tr("Date and Time"), text: $session.input.text, timeZone: session.inputTimeZone)
        } else {
          StudioHeroInputField(
            placeholder: L10n.tr("Unix timestamp…"),
            text: $session.input.text,
            fontSize: 26,
            accent: .green,
            onSubmit: session.run
          ) {
            Text(isMillis ? "ms" : "s")
              .font(.system(size: 13, weight: .semibold, design: .monospaced))
              .foregroundStyle(.secondary)
          }
        }
      }

      if !fields.isEmpty {
        WorkbenchSection(title: L10n.tr("Parameters")) {
          ForEach(fields) { field in
            if field.id == "unit", case .choice(let choices) = field.kind {
              ToolFormRow(title: field.label) {
                SlidingPillBar(
                  options: choices.map {
                    SlidingPillOption(id: $0, title: ToolOptionLabels.title($0), tint: .orange)
                  },
                  selection: fieldBinding(field),
                  compact: true
                )
              }
            } else {
              ToolParameterFields(options: $session.options, fields: [field])
            }
          }
        }
      }
    }
  }

  // MARK: - Date & Time Zones

  private var dateTimeWorkbench: some View {
    let operation = session.operation
    let sourceZoneField = fields.first { $0.id == "sourceZone" }
    let targetZoneField = fields.first { $0.id == "zone" }
    let daysField = fields.first { $0.id == "days" }
    let otherField = fields.first { $0.id == "other" }

    return VStack(alignment: .leading, spacing: 20) {
      WorkbenchSection(title: session.presentation.inputTitle) {
        DateValueControl(title: L10n.tr("Date and Time"), text: $session.input.text, timeZone: session.inputTimeZone)
      }

      if operation == "zones", let sourceZoneField, let targetZoneField {
        WorkbenchSection(title: L10n.tr("Time Zones")) {
          ToolFormRow(title: sourceZoneField.label) {
            TimeZoneControl(title: sourceZoneField.label, selection: fieldBinding(sourceZoneField))
          }
          HStack {
            Spacer().frame(width: 124)
            Button {
              withAnimation(StudioMotion.bouncy(reduceMotion)) {
                swapZonesAngle += 180
                let source = sourceZoneField.read(session.options)
                let target = targetZoneField.read(session.options)
                sourceZoneField.write(&session.options, target)
                targetZoneField.write(&session.options, source)
              }
            } label: {
              HStack(spacing: 5) {
                Image(systemName: "arrow.up.arrow.down")
                  .rotationEffect(.degrees(swapZonesAngle))
                Text(L10n.tr("Swap Time Zones"))
              }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
          }
          ToolFormRow(title: targetZoneField.label) {
            TimeZoneControl(title: targetZoneField.label, selection: fieldBinding(targetZoneField))
          }
        }
      } else {
        WorkbenchSection(title: L10n.tr("Parameters")) {
          if let daysField, case .integer(let range) = daysField.kind {
            let daysBinding = Binding(
              get: { Int(daysField.read(session.options)) ?? 1 },
              set: { daysField.write(&session.options, String($0)) }
            )
            ToolFormRow(title: daysField.label) {
              VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                  TextField(daysField.label, value: daysBinding, format: .number.grouping(.never))
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 13, design: .monospaced))
                    .frame(width: 84)
                  Stepper(daysField.label, value: daysBinding, in: range).labelsHidden().fixedSize()
                }
                PresetChipBar(items: [-30, -7, -1, 1, 7, 30].map { delta in
                  PresetChipItem(
                    id: "day-\(delta)",
                    title: delta > 0 ? "+\(delta)" : "\(delta)",
                    monospaced: true,
                    active: daysBinding.wrappedValue == delta
                  ) { daysBinding.wrappedValue = delta }
                })
              }
            }
          }
          if let otherField {
            ToolParameterFields(options: $session.options, fields: [otherField])
          }
          if let targetZoneField {
            ToolFormRow(title: targetZoneField.label) {
              TimeZoneControl(title: targetZoneField.label, selection: fieldBinding(targetZoneField))
            }
          }
        }
      }
    }
  }

  // MARK: - Cron

  private var cronPresets: [(String, String)] {
    [
      ("*/5 * * * *", L10n.tr("Every 5m")),
      ("0 * * * *", L10n.tr("Hourly")),
      ("0 9 * * *", L10n.tr("Daily 09:00")),
      ("*/15 9-18 * * 1-5", L10n.tr("Workdays")),
      ("0 9 * * 1", L10n.tr("Mondays")),
      ("0 0 1 * *", L10n.tr("Monthly")),
    ]
  }

  private func cronFieldHint(_ token: String) -> String {
    if token == "*" { return "*" }
    if token.hasPrefix("*/") { return "÷ \(token.dropFirst(2))" }
    if token.contains("-") { return token }
    if token.contains(",") { return token }
    return token
  }

  private var cronFieldTints: [Color] {
    [.indigo, .blue, .teal, .orange, .purple]
  }

  private func cronTokensForEditing() -> [String] {
    var parts = session.input.text.split(whereSeparator: \.isWhitespace).map(String.init)
    while parts.count < 5 { parts.append("*") }
    return Array(parts.prefix(5))
  }

  private func applyCronToken(_ token: String, at index: Int) {
    var parts = cronTokensForEditing()
    guard parts.indices.contains(index) else { return }
    parts[index] = token
    session.input.text = parts.joined(separator: " ")
  }

  private func cronFieldChoices(for index: Int) -> [(title: String, token: String)] {
    switch index {
    case 0:
      return [("*", "*"), ("*/5", "*/5"), ("*/10", "*/10"), ("*/15", "*/15"), ("*/30", "*/30"), ("0", "0"), ("30", "30")]
    case 1:
      return [("*", "*"), ("0", "0"), ("9", "9"), ("9-18", "9-18"), ("*/2", "*/2"), ("*/6", "*/6"), ("18", "18")]
    case 2:
      return [("*", "*"), ("1", "1"), ("15", "15"), ("1-15", "1-15"), ("1,15", "1,15")]
    case 3:
      return [("*", "*"), ("1", "1"), ("1,7", "1,7"), ("1,4,7,10", "1,4,7,10")]
    default:
      return [("*", "*"), ("1-5", "1-5"), ("0,6", "0,6"), ("1", "1"), ("5", "5"), ("0", "0")]
    }
  }

  private var cronWorkbench: some View {
    let tokens = session.input.text.split(whereSeparator: \.isWhitespace).map(String.init)
    let labels = [
      L10n.tr("Minute"), L10n.tr("Hour"), L10n.tr("Day"), L10n.tr("Month"), L10n.tr("Weekday"),
    ]
    let validFieldCount = tokens.count == 5
    let currentToken = activeCronField < tokens.count ? tokens[activeCronField] : "*"

    return VStack(alignment: .leading, spacing: 20) {
      WorkbenchSection(
        title: session.presentation.inputTitle,
        subtitle: validFieldCount ? L10n.tr("5 fields") : L10n.tr("Requires 5 fields")
      ) {
        StudioHeroInputField(
          placeholder: "*/15 9-18 * * 1-5",
          text: $session.input.text,
          fontSize: 25,
          accent: cronFieldTints[min(max(activeCronField, 0), 4)],
          onSubmit: session.run
        )

        HStack(spacing: 8) {
          ForEach(0..<5, id: \.self) { index in
            let token = index < tokens.count ? tokens[index] : "—"
            let present = index < tokens.count
            let tint = cronFieldTints[index]
            let selected = activeCronField == index
            Button {
              withAnimation(StudioMotion.snappy(reduceMotion)) {
                activeCronField = index
              }
            } label: {
              VStack(spacing: 4) {
                Text(cronFieldHint(token))
                  .font(.system(size: 14, weight: .semibold, design: .monospaced))
                  .foregroundStyle(present ? .primary : .tertiary)
                  .lineLimit(1)
                Text(labels[index])
                  .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                  .foregroundStyle(selected || present ? tint : .secondary)
                  .lineLimit(1)
              }
              .frame(maxWidth: .infinity)
              .padding(.vertical, 10).padding(.horizontal, 4)
              .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                  .fill(selected ? tint.opacity(0.14) : present ? tint.opacity(0.06) : Color(nsColor: .workspaceSubtleSurface))
              )
              .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                  .strokeBorder(
                    selected ? tint.opacity(0.7) : present ? tint.opacity(0.28) : .primary.opacity(0.08),
                    lineWidth: selected ? 1.5 : 0.75
                  )
              }
            }
            .buttonStyle(TactileCardButtonStyle(cornerRadius: 9, pressScale: 0.96))
          }
        }
        .animation(StudioMotion.snappy(reduceMotion), value: tokens)

        VStack(alignment: .leading, spacing: 6) {
          Text(labels[min(max(activeCronField, 0), 4)])
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(cronFieldTints[min(max(activeCronField, 0), 4)])
          PresetChipBar(items: cronFieldChoices(for: activeCronField).map { item in
            PresetChipItem(
              id: "cf-\(activeCronField)-\(item.token)",
              title: item.title,
              monospaced: true,
              tint: cronFieldTints[min(max(activeCronField, 0), 4)],
              active: currentToken == item.token
            ) {
              applyCronToken(item.token, at: activeCronField)
            }
          })
        }
      }

      WorkbenchSection(title: L10n.tr("Presets")) {
        PresetChipBar(items: cronPresets.map { expression, label in
          PresetChipItem(
            id: expression,
            title: "\(label) · \(expression)",
            monospaced: true,
            active: session.input.text.trimmingCharacters(in: .whitespacesAndNewlines) == expression
          ) {
            session.input.text = expression
          }
        })
      }

      if !fields.isEmpty {
        WorkbenchSection(title: L10n.tr("Parameters")) {
          ToolParameterFields(options: $session.options, fields: fields)
        }
      }
    }
  }

  private func fieldBinding(_ field: OptionField<T.Options>) -> Binding<String> {
    Binding(get: { field.read(session.options) }, set: { field.write(&session.options, $0) })
  }
}

struct TimestampLiveResultView: View {
  let inputText: String
  let unit: String
  let timezoneID: String
  let onCopied: () -> Void
  @State private var copiedKey: String?

  private var resolvedDate: Date? {
    let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty,
      let zone = TimeZone(identifier: timezoneID)
    else { return nil }
    if let n = Double(trimmed), n.isFinite {
      let date = Date(timeIntervalSince1970: n / (unit == "milliseconds" ? 1000 : 1))
      return Dates.supportedRange.contains(date) ? date : nil
    }
    if let parsed = Dates.parse(trimmed, timeZone: zone), Dates.supportedRange.contains(parsed) {
      return parsed
    }
    return nil
  }

  var body: some View {
    if let date = resolvedDate, let zone = TimeZone(identifier: timezoneID) {
      let rel = RelativeDateTimeFormatter()
      let entries: [(String, String, Color)] = [
        (L10n.tr("Date and Time"), Dates.display(date, timeZone: zone, milliseconds: true), .orange),
        ("ISO-8601", Dates.iso(date), .indigo),
        (L10n.tr("Time Zone"), Dates.zoneLabel(zone, at: date), .teal),
        (L10n.tr("Relative Time"), rel.localizedString(for: date, relativeTo: Date()), .purple),
        (L10n.tr("Unix Seconds"), Dates.timestamp(date, milliseconds: false), .blue),
        (L10n.tr("Unix Milliseconds"), Dates.timestamp(date, milliseconds: true), .blue),
      ]

      ScrollView {
        VStack(alignment: .leading, spacing: 10) {
          ForEach(entries, id: \.0) { label, value, tint in
            let copied = copiedKey == label
            Button {
              guard Clipboard.copy(value) else { return }
              onCopied()
              copiedKey = label
              Task {
                try? await Task.sleep(for: .seconds(1.2))
                if copiedKey == label { copiedKey = nil }
              }
            } label: {
              HStack(spacing: 12) {
                Circle().fill(tint).frame(width: 6, height: 6)
                Text(label)
                  .font(.system(size: 11.5, weight: .semibold))
                  .foregroundStyle(.secondary)
                  .frame(width: 120, alignment: .leading)
                Text(value)
                  .font(.system(size: 13, weight: .medium, design: .monospaced))
                  .foregroundStyle(.primary)
                  .textSelection(.enabled)
                  .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                  .font(.system(size: 11))
                  .foregroundStyle(copied ? .green : .secondary)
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
        }
        .padding(14)
      }
    }
  }
}
