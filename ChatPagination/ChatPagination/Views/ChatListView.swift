import SwiftUI

private enum ChatPalette {
    static let ink = Color(red: 0.10, green: 0.16, blue: 0.20)
    static let muted = Color(red: 0.34, green: 0.40, blue: 0.43)
    static let accent = Color(red: 0.04, green: 0.40, blue: 0.37)
    static let paper = Color(red: 0.96, green: 0.97, blue: 0.95)
    static let line = Color(red: 0.85, green: 0.89, blue: 0.86)
}

private enum ChatRow: Identifiable {
    case day(Date)
    case message(any MessageItem)
    case end

    var id: String {
        switch self {
        case .day(let date): return "day-\(date.timeIntervalSince1970)"
        case .message(let item): return "message-\(item.messages.first?.id.uuidString ?? "empty")"
        case .end: return "chat-end"
        }
    }
}

struct ChatListView: View {
    @StateObject private var model: ChatListViewModel
    @State private var jumpRequest = 0

    init(repository: any FetchMessageRepositoryProtocol = MockMessageRepository()) {
        _model = StateObject(wrappedValue: ChatListViewModel(fetchMessageRepository: repository))
    }

    private var rows: [ChatRow] {
        var result: [ChatRow] = []
        for group in model.groups {
            result.append(.day(group.date))
            result.append(contentsOf: group.messages.map { .message($0) })
        }
        result.append(.end)
        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack(alignment: .bottomTrailing) {
                ChatScrollView(
                    revision: model.revision,
                    firstMessageID: model.groups.first?.messages.first?.messages.first?.id,
                    hasOlder: model.hasOlder,
                    hasNewer: model.hasNewer,
                    jumpRequest: jumpRequest,
                    onOlder: { model.loadOlder() },
                    onNewer: { model.loadNewer() },
                    onAtBottom: { model.updateAtLatest($0) }
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(rows) { row in
                            rowView(row)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
                    .fixedSize(horizontal: false, vertical: true)
                    .environment(\.colorScheme, .light)
                }
                jumpButton {
                    model.loadThroughLatest()
                    jumpRequest += 1
                }
                .padding(.trailing, 16)
                .padding(.bottom, 14)
            }
            footer
        }
        .background(ChatPalette.paper)
        .preferredColorScheme(.light)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 15)
                    .fill(ChatPalette.accent)
                    .frame(width: 48, height: 48)
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Studio Lounge")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(ChatPalette.ink)
                HStack(spacing: 5) {
                    Circle().fill(ChatPalette.accent).frame(width: 7, height: 7)
                    Text("Chat history · Demo room")
                        .font(.caption)
                        .foregroundStyle(ChatPalette.muted)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(.white)
        .overlay(alignment: .bottom) { ChatPalette.line.frame(height: 1) }
    }

    private var footer: some View {
        HStack {
            Button {
                let follow = model.isAtLatest
                model.addDummyMessage()
                // Reaching the latest end before insertion keeps the conversation following.
                if follow { jumpRequest += 1 }
            } label: {
                Label("Add demo message", systemImage: "plus.bubble.fill")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(ChatPalette.accent, in: Capsule())
            }
            .accessibilityHint("Simulates an incoming message")
            .accessibilityIdentifier("addDemoMessage")
            Spacer()
            Text("SIMULATION")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(ChatPalette.muted)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.white)
        .overlay(alignment: .top) { ChatPalette.line.frame(height: 1) }
    }

    @ViewBuilder
    private func rowView(_ row: ChatRow) -> some View {
        switch row {
        case .day(let date):
            HStack(spacing: 10) {
                ChatPalette.line.frame(height: 1)
                Text(date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(ChatPalette.muted)
                    .fixedSize()
                ChatPalette.line.frame(height: 1)
            }
            .padding(.vertical, 5)
        case .message(let item):
            if let message = item.messages.first {
                MessageBubble(item: item, message: message)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("chatMessage-\(message.id.uuidString)")
            }
        case .end:
            Color.clear.frame(height: 1)
                .accessibilityHidden(true)
        }
    }

    private func jumpButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "arrow.down.to.line")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(ChatPalette.ink, in: Circle())
                .shadow(color: .black.opacity(0.18), radius: 5, y: 2)
                .overlay(alignment: .topTrailing) {
                    if model.unreadCount > 0 {
                        Text(model.unreadCount > 99 ? "99+" : "\(model.unreadCount)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .frame(minWidth: 21, minHeight: 21)
                            .background(Color(red: 0.72, green: 0.20, blue: 0.16), in: Capsule())
                            .offset(x: 6, y: -5)
                    }
                }
        }
        .accessibilityIdentifier("jumpToLatest")
        .accessibilityLabel("Scroll to latest messages")
        .accessibilityValue(model.unreadCount > 0 ? "\(model.unreadCount) unread" : "No unread messages")
    }

}
