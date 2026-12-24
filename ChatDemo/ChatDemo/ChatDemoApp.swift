import SwiftUI

@main
struct ChatDemoApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                ChatView(viewModel: ChatViewModel(repository: MockChatRepository()))
            }
        }
    }
}
