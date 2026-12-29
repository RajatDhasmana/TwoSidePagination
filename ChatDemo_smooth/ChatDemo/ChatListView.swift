import SwiftUI

@MainActor
struct ChatListView: View {
    @State private var viewModel = ChatListViewModel(fetchMessageRepository: MockMessageRepository())
    @State private var alertText: String?
    @State private var collage: CollageSelection?
    @State private var replyingTo: (any MessageItem)?
    @State private var didOpen = false
    var targetMessageId: String? = nil   // set when opened from search, a notification, etc.

    var body: some View {
        ChatCollectionView(
            rows: viewModel.rows,
            scrollCommand: viewModel.scrollCommand,
            onTap: { item, message in
                if item is CollageMessage {
                    collage = CollageSelection(messages: item.messages, selectedId: message.id)
                } else {
                    alertText = "Tapped message #\(message.id)"
                }
            },
            onReply: { replyingTo = $0 },
            onLongPress: { alertText = "Long pressed message #\($0.id)" },
            onNearTop: { Task { await viewModel.loadOlder() } },
            onNearBottom: { Task { await viewModel.loadNewer() } },
            onAtBottom: { viewModel.reachedBottom($0) }
        )
        .overlay(alignment: .top) { if viewModel.isLoadingOlder { ProgressView().padding() } }
        .overlay(alignment: .bottom) { if viewModel.isLoadingNewer { ProgressView().padding() } }
        .overlay(alignment: .bottomTrailing) { scrollButton }
        .safeAreaInset(edge: .bottom) { replyBar }
        .navigationDestination(item: $collage) { CollageDetailView(selection: $0) }
        .navigationTitle("Chat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu("Jump") {
                ForEach([5, 150, 290], id: \.self) { id in
                    Button("Message #\(id)") { Task { guard let messageId = await viewModel.fetchMessageRepository.messageId(number: id) else { return }
                        await viewModel.jump(to: messageId) } }
                }
            }
            Button("Add Message") { Task { await viewModel.receiveDummyMessage() } }
        }
        .alert(alertText ?? "", isPresented: Binding(
            get: { alertText != nil }, set: { if !$0 { alertText = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .task {
            guard !didOpen else { return }   // don't jump again when coming back
            didOpen = true
            if let targetMessageId { await viewModel.jump(to: targetMessageId) }
            else { await viewModel.loadInitial() }
        }
    }

    @ViewBuilder private var replyBar: some View {
        if let item = replyingTo {
            HStack {
                VStack(alignment: .leading) {
                    Text("Replying to").font(.caption).foregroundStyle(.secondary)
                    Text(item is CollageMessage ? "\(item.messages.count) photos"
                         : item.messages[0].messageType == "image" ? "Photo" : item.messages[0].body)
                        .lineLimit(1)
                }
                Spacer()
                Button("Cancel", systemImage: "xmark.circle.fill") { replyingTo = nil }
                    .labelStyle(.iconOnly)
            }
            .padding()
            .background(.bar)
        }
    }

    @ViewBuilder private var scrollButton: some View {
        if !viewModel.isAtBottom {
            Button {
                Task { await viewModel.jumpToBottom() }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .background(.regularMaterial, in: Circle())
                    .shadow(radius: 3)
            }
            .overlay(alignment: .topTrailing) {
                if viewModel.unreadCount > 0 {
                    Text("\(viewModel.unreadCount)")
                        .font(.caption2.bold())
                        .foregroundStyle(.white)
                        .padding(6)
                        .background(.red, in: Capsule())
                        .offset(x: 6, y: -8)
                }
            }
            .padding()
            .accessibilityLabel("Scroll to bottom, \(viewModel.unreadCount) new messages")
        }
    }
}
