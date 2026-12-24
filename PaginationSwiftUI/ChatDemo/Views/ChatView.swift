import SwiftUI

struct ChatView: View {
    @State private var viewModel: ChatViewModel
    @State private var isAtBottom = true
    @State private var visible = VisibleRows()
    @GestureState private var isDragging = false   // resets itself if cancelled
    @State private var isReady = false   // true once the initial position is set

    init(viewModel: ChatViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScrollViewReader { proxy in
            list(proxy)
        }
    }

    /// Inverted List: the first row is the newest message, drawn at the bottom.
    private func list(_ proxy: ScrollViewProxy) -> some View {
        List {
            ForEach(viewModel.messages.reversed()) { message in
                MessageBubble(message: message)
                    .scaleEffect(x: 1, y: -1)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                    .onAppear { appeared(message.id, proxy) }
                    .onDisappear { disappeared(message.id) }
            }
        }
        .listStyle(.plain)
        .simultaneousGesture(DragGesture().updating($isDragging) { _, state, _ in state = true })
        .onChange(of: isDragging) { _, dragging in
            guard dragging else { return }
            visible.canLoadNewer = true   // one newer page per swipe
            // Covers a swipe that starts when already at the loaded bottom.
            if let newest = viewModel.messages.last?.id,
               visible.ids.contains(where: { $0 > newest - 5 }) {
                loadNewerOnce(proxy)
            }
        }
        .scaleEffect(x: 1, y: -1)
        .onChange(of: viewModel.scrollToBottomToken) {
            Task {
                await Task.yield()   // let the List apply the new rows first
                if let newest = viewModel.messages.last?.id {
                    // Inverted: .top is the visual bottom.
                    withAnimation { proxy.scrollTo(newest, anchor: .top) }
                }
            }
        }
        // Spinners are overlays so they never shift the content.
        .overlay(alignment: .top) { spinner(viewModel.isLoadingOlder) }
        .overlay(alignment: .bottom) { spinner(viewModel.isLoadingNewer) }
        .overlay(alignment: .bottomTrailing) {
            if !viewModel.messages.isEmpty && (!isAtBottom || viewModel.hasNewer) {
                Button {
                    Task { await viewModel.jumpToLatest() }
                } label: {
                    Group {
                        if viewModel.isJumping {
                            ProgressView()
                        } else {
                            Image(systemName: "chevron.down")
                        }
                    }
                    .frame(width: 44, height: 44)
                    .background(.regularMaterial, in: .circle)
                    .shadow(radius: 3)
                    .overlay(alignment: .topTrailing) {
                        if viewModel.unreadCount > 0 {
                            Text(viewModel.unreadCount > 99 ? "99+" : "\(viewModel.unreadCount)")
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.red, in: .capsule)
                                .offset(x: 6, y: -6)
                        }
                    }
                }
                .padding(16)
                .accessibilityLabel("Scroll to bottom, \(viewModel.unreadCount) new messages")
            }
        }
        .overlay {
            if viewModel.isLoadingInitial {
                ProgressView()
            } else if let error = viewModel.errorMessage {
                Button("\(error)\nTap to retry") {
                    Task { await start(proxy) }
                }
            }
        }
        .navigationTitle("Chat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Add message", systemImage: "plus.message") {
                Task { await keepingPosition(proxy) { await viewModel.receiveDummyMessage() } }
            }
        }
        .task { await start(proxy) }
    }

    private func start(_ proxy: ScrollViewProxy) async {
        guard !isReady else { return }
        await viewModel.loadInitial()
        guard let oldest = viewModel.messages.first?.id else { return }
        try? await Task.sleep(for: .milliseconds(100))
        proxy.scrollTo(oldest, anchor: .bottom)   // visual top
        try? await Task.sleep(for: .milliseconds(100))
        isReady = true
    }

    private func appeared(_ id: Int, _ proxy: ScrollViewProxy) {
        visible.ids.insert(id)
        let messages = viewModel.messages
        guard let oldest = messages.first?.id, let newest = messages.last?.id else { return }

        // Older rows go to the end of the data, so nothing needs restoring.
        if id < oldest + 5 {
            Task { await viewModel.loadOlder() }
        }
        guard isReady else { return }
        if id == newest { setAtBottom(true) }
        if id > newest - 5 {
            loadNewerOnce(proxy)
        }
    }

    private func loadNewerOnce(_ proxy: ScrollViewProxy) {
        guard visible.canLoadNewer, viewModel.hasNewer else { return }
        visible.canLoadNewer = false
        Task { await keepingPosition(proxy) { await viewModel.loadNewer() } }
    }

    private func disappeared(_ id: Int) {
        visible.ids.remove(id)
        if id == viewModel.messages.last?.id { setAtBottom(false) }
    }

    private func setAtBottom(_ value: Bool) {
        isAtBottom = value
        viewModel.updateAtBottom(value)
    }

    /// Newer messages are inserted at row 0, so scroll back to the row that was at the bottom.
    private func keepingPosition(_ proxy: ScrollViewProxy, _ change: () async -> Void) async {
        let newestBefore = viewModel.messages.last?.id
        let token = viewModel.scrollToBottomToken
        await change()
        // Read before the List redraws. Skip if nothing was added or we are following.
        guard viewModel.messages.last?.id != newestBefore,
              token == viewModel.scrollToBottomToken,
              let anchor = visible.ids.max() else { return }
        try? await Task.sleep(for: .milliseconds(50))   // let the rows be inserted
        proxy.scrollTo(anchor, anchor: .top)
        setAtBottom(false)
    }

    @ViewBuilder
    private func spinner(_ visible: Bool) -> some View {
        if visible {
            ProgressView()
                .padding(8)
                .background(.thinMaterial, in: .circle)
        }
    }
}

/// A reference type, so tracking visible rows doesn't redraw the view.
private final class VisibleRows {
    var ids: Set<Int> = []
    var canLoadNewer = false
}
