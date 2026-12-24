import SwiftUI

struct ChatView: View {
    @State private var viewModel: ChatViewModel
    @State private var isAtBottom = true

    init(viewModel: ChatViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        MessageList(
            messages: viewModel.messages,
            scrollToBottomToken: viewModel.scrollToBottomToken,
            onAtBottomChange: {
                isAtBottom = $0
                viewModel.updateAtBottom($0)
            },
            onNearTop: { Task { await viewModel.loadOlder() } },
            onNearBottom: { Task { await viewModel.loadNewer() } }
        )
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
                    Task { await viewModel.loadInitial() }
                }
            }
        }
        .navigationTitle("Chat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Add message", systemImage: "plus.message") {
                Task { await viewModel.receiveDummyMessage() }
            }
        }
        .task { await viewModel.loadInitial() }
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
