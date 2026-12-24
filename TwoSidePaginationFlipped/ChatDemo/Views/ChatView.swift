import SwiftUI

struct ChatView: View {
    @State private var viewModel: ChatViewModel
    init(viewModel: ChatViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        MessageList(
            messages: viewModel.messages,
            onNearTop: { Task { await viewModel.loadOlder() } },
            onNearBottom: { Task { await viewModel.loadNewer() } }
        )
        // Spinners are overlays so they never shift the content.
        .overlay(alignment: .top) { spinner(viewModel.isLoadingOlder) }
        .overlay(alignment: .bottom) { spinner(viewModel.isLoadingNewer) }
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
