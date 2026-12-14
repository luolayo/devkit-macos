import DevKitCore
import SwiftUI

@MainActor @Observable final class SocketSession {
  struct Message: Identifiable {
    let id = UUID()
    let directionKey: String
    var direction: String { L10n.text(directionKey) }
    let text: String
    let time = Date()
  }
  var url = ""
  var draft = ""
  var headers = "{}"
  var connected = false
  var connecting = false
  var messages: [Message] = []
  var error: String?
  private var statusMessage: LocalizedMessage = "Not Connected"
  private var closeReason = ""
  var status: String { L10n.tr(statusMessage) + (closeReason.isEmpty ? "" : ": " + closeReason) }
  private var session: URLSession?
  private var socket: URLSessionWebSocketTask?
  private var receiver: Task<Void, Never>?
  private var generation = UUID()
  private var totalBytes = 0
  func setStatus(_ message: LocalizedMessage) { statusMessage = message; closeReason = "" }
  func connect() {
    disconnect()
    do {
      guard let endpoint = URL(string: url),
        ["ws", "wss"].contains(endpoint.scheme?.lowercased() ?? ""), endpoint.host != nil,
        endpoint.user == nil, endpoint.password == nil
      else { throw ToolFailure(L10n.tr("Enter a ws:// or wss:// URL.")) }
      var request = URLRequest(url: endpoint)
      request.allHTTPHeaderFields = try NetworkSupport.headers(headers)
      let session = NetworkSupport.session(persistentConnection: true)
      self.session = session
      let socket = session.webSocketTask(with: request)
      socket.maximumMessageSize = 1024 * 1024
      self.socket = socket
      socket.resume()
      connecting = true
      statusMessage = "Connecting…"; closeReason = ""
      error = nil
      let current = generation
      receiver = Task {
        do {
          try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, any Error>) in
            socket.sendPing { error in
              if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            }
          }
          guard generation == current else { return }
          connected = true
          connecting = false
          statusMessage = "Connected"
          while !Task.isCancelled {
            let message = try await socket.receive()
            guard generation == current else { return }
            switch message {
            case .string(let value): try append("Received", value)
            case .data(let bytes): try append("Received · Hex", hex(bytes))
            @unknown default: break
            }
          }
        } catch {
          guard generation == current else { return }
          let code = socket.closeCode
          let reason = socket.closeReason.flatMap { String(data: $0, encoding: .utf8) } ?? ""
          disconnect()
          if code == .normalClosure || code == .goingAway {
            self.error = nil
            statusMessage = "Remote closed normally (\(code.rawValue))"
            closeReason = reason
          } else {
            self.error = NetworkSupport.message(for: error)
            statusMessage = code == .invalid ? "Connection interrupted unexpectedly" : "Remote closed (\(code.rawValue))"
            closeReason = reason
          }
        }
      }
    } catch { self.error = NetworkSupport.message(for: error) }
  }
  func send() {
    guard connected, let socket else { return }
    let text = draft
    let current = generation
    guard text.utf8.count <= 1024 * 1024 else {
      error = L10n.tr("Each message is limited to 1 MiB.")
      return
    }
    Task {
      do {
        try await socket.send(.string(text))
        guard generation == current else { return }
        try append("Send", text)
      } catch { if generation == current { self.error = NetworkSupport.message(for: error) } }
    }
  }
  func disconnect() {
    generation = UUID()
    receiver?.cancel()
    receiver = nil
    socket?.cancel(with: .normalClosure, reason: nil)
    socket = nil
    session?.invalidateAndCancel()
    session = nil
    connected = false
    connecting = false
    statusMessage = "Disconnected"; closeReason = ""
  }
  func clear() {
    messages = []
    totalBytes = 0
  }
  private func append(_ direction: String, _ text: String) throws {
    try require(
      messages.count < 1000 && totalBytes + text.utf8.count <= 5 * 1024 * 1024,
      L10n.tr("The session reached 1,000 messages or 5 MiB. Clear it and reconnect."))
    totalBytes += text.utf8.count
    messages.append(Message(directionKey: direction, text: text))
  }
}

struct WebSocketWorkspace: View {
  @Bindable var bridge: WorkspaceBridge
  @Bindable var model: SocketSession
  @State private var pane = "send"
  @State private var copiedMessageID: UUID?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var body: some View {
    VStack(spacing: WorkspaceMetrics.paneGap) {
      HStack(spacing: 10) {
        HStack(spacing: 6) {
          Image(systemName: "circle.fill")
            .font(.system(size: 8))
            .foregroundStyle(model.connected ? Color.green : model.connecting ? Color.orange : Color.secondary.opacity(0.4))
            .symbolEffect(.pulse, isActive: (model.connected || model.connecting) && !reduceMotion)
          Text(model.status)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(model.connected ? Color.green : model.connecting ? Color.orange : .secondary)
            .lineLimit(1)
        }
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(Color(nsColor: .workspaceSubtleSurface), in: Capsule())
        .animation(StudioMotion.snappy(reduceMotion), value: model.connected)
        .animation(StudioMotion.snappy(reduceMotion), value: model.connecting)

        TextField(L10n.tr("wss:// or ws:// URL"), text: $model.url)
          .textFieldStyle(.plain)
          .font(.system(size: 13, weight: .medium, design: .monospaced))
          .padding(.horizontal, 10).padding(.vertical, 6)
          .background(Color(nsColor: .workspaceSubtleSurface), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
          .disabled(model.connected || model.connecting)

        Button { model.send() } label: { Label(L10n.tr("Send Message"), systemImage: "paperplane.fill") }
          .buttonStyle(.borderedProminent)
          .disabled(!model.connected)
      }
      .padding(.horizontal, 12).padding(.vertical, 8)
      .flushWorkbenchRibbon()

      GeometryReader { bounds in
        let split = bounds.size.width >= 720
        VStack(spacing: 8) {
          if !split {
            SlidingPillBar(
              options: [
                SlidingPillOption(id: "send", title: L10n.tr("Send"), symbol: "paperplane", tint: .cyan),
                SlidingPillOption(id: "messages", title: L10n.tr("Messages (\(model.messages.count))"), symbol: "bubble.left.and.bubble.right", tint: .cyan),
              ],
              selection: $pane,
              compact: true
            )
          }
          WorkspacePaneDeck(roles: [.input, .output],
            visible: split ? [.input, .output] : [pane == "send" ? .input : .output],
            titles: [.input: L10n.tr("Send Message"), .output: L10n.tr("Session Messages")],
            symbols: [.input: "paperplane", .output: "bubble.left.and.bubble.right"],
            initialFraction: 0.44,
            actions: { role in
              if role == .output {
                Button { copy() } label: { Label(L10n.tr("Copy"), systemImage: "doc.on.doc") }
                  .disabled(model.messages.isEmpty)
                  .help(L10n.tr("Copy All Messages"))
                ToolPaneDivider()
                Button { model.clear() } label: { Label(L10n.tr("Clear Messages"), systemImage: "trash") }
                  .labelStyle(.iconOnly)
                  .buttonStyle(PaneHeaderButtonStyle(destructive: true))
                  .disabled(model.messages.isEmpty)
                  .help(L10n.tr("Clear Messages"))
              }
            }) { role in
            if role == .input { sendPane } else { messagesPane }
          }
        }.animation(WorkspaceMotion.layout(reduceMotion: reduceMotion), value: split)
      }
      if let error = model.error {
        Text(error)
          .font(.callout)
          .foregroundStyle(.orange)
          .padding(12)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
      }
    }
    .padding(WorkspaceMetrics.inset)
    .background(Color(nsColor: .workspaceBase))
    .animation(WorkspaceMotion.layout(reduceMotion: reduceMotion), value: model.error != nil)
    .onChange(of: bridge.runRequest) { toggle() }
    .onChange(of: bridge.copyRequest) { copy() }
    .onChange(of: model.connected || model.connecting, initial: true) { _, active in
      if bridge.running != active { bridge.running = active }
    }
  }
  private var sendPane: some View {
    VStack(spacing: 0) {
      CodeEditor(text: $model.draft, label: L10n.tr("WebSocket Message to Send"))
    }.frame(minWidth: 220, maxWidth: .infinity, maxHeight: .infinity)
  }
  private var messagesPane: some View {
    VStack(spacing: 0) {
      if model.messages.isEmpty {
        WorkspaceEmptyState(
          title: L10n.tr("Waiting for Messages"),
          detail: L10n.tr("Connect and send text manually. Results stay in this tab."),
          symbol: "network",
          tint: .cyan
        ) { EmptyView() }
      } else {
        ScrollView {
          LazyVStack(spacing: 0) {
            ForEach(model.messages) { message in
              let isSend = message.directionKey == "Send"
              let copied = copiedMessageID == message.id
              Button {
                if Clipboard.copy(message.text) {
                  model.setStatus("Message Copied")
                  copiedMessageID = message.id
                }
              } label: {
                VStack(alignment: .leading, spacing: 6) {
                  HStack(spacing: 8) {
                    Label(message.direction, systemImage: isSend ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                      .font(.system(size: 11, weight: .semibold))
                      .foregroundStyle(isSend ? Color.blue : Color.green)
                    Spacer()
                    if copied {
                      Label(L10n.tr("Copied"), systemImage: "checkmark")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Color.green)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    }
                    Text(message.time, style: .time)
                      .font(.system(size: 10.5, design: .monospaced))
                      .foregroundStyle(.tertiary)
                  }
                  HighlightedText(text: String(message.text.prefix(5000)))
                    .lineLimit(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              .help(L10n.tr("Click to copy the full message"))
              Divider().opacity(0.45)
            }
          }
          .animation(StudioMotion.spring(reduceMotion), value: model.messages.count)
        }
      }
      PaneFooterBar {
        Text(model.status).lineLimit(1)
      } trailing: {
        Text(L10n.tr("Messages: \(model.messages.count)")).monospacedDigit()
      }
    }.frame(minWidth: 250, maxWidth: .infinity, maxHeight: .infinity)
  }
  private func toggle() {
    if model.connected || model.connecting {
      model.disconnect()
      bridge.running = false
    } else {
      model.connect()
      bridge.running = model.connected || model.connecting
    }
  }
  private func copy() {
    if Clipboard.copy(model.messages.map { "[\($0.direction)] \($0.text)" }.joined(separator: "\n"))
    {
      model.setStatus("Session Copied")
    }
  }
}

struct SocketConfiguration: View {
  @Bindable var model: SocketSession
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        Text(L10n.tr("Tool Configuration")).font(.system(size: 12, weight: .semibold))
        Text(L10n.tr("Headers")).font(.callout).foregroundStyle(.secondary)
        KeyValueEditor(text: $model.headers, kind: .headers).disabled(model.connected || model.connecting)
          .textFieldStyle(.roundedBorder).disabled(model.connected || model.connecting)
      }.padding(18)
    }
  }
}
struct SocketFooter: View {
  @Bindable var model: SocketSession
  var body: some View {
    HStack {
      Text(model.status)
      Spacer()
      Text(L10n.tr("Messages: \(model.messages.count) · Session is not saved"))
    }.font(.system(size: 11)).foregroundStyle(.secondary)
  }
}
