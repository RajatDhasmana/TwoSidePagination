import Foundation
import Observation

@MainActor
@Observable
final class ChatViewModel {
    private(set) var messages: [Message] = []
    private(set) var isLoadingInitial = false
    private(set) var isLoadingOlder = false
    private(set) var isLoadingNewer = false
    private(set) var errorMessage: String?

    private var hasOlder = true
    private(set) var hasNewer = true
    private(set) var isJumping = false
    private(set) var scrollToBottomToken = 0
    private(set) var unreadCount = 0
    private var isAtBottom = true
    private var generation = 0   // changes when the loaded window is replaced
    private let repository: any ChatRepository
    private let pageSize = 30

    init(repository: any ChatRepository) {
        self.repository = repository
    }

    func loadInitial() async {
        guard messages.isEmpty, !isLoadingInitial else { return }
        isLoadingInitial = true
        errorMessage = nil
        defer { isLoadingInitial = false }
        do {
            let page = try await repository.initialPage(limit: pageSize)
            messages = page.messages
            hasOlder = page.hasOlder
            hasNewer = page.hasNewer
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func updateAtBottom(_ value: Bool) {
        isAtBottom = value
        if value && !hasNewer { unreadCount = 0 }
    }

    func receiveDummyMessage() async {
        guard !messages.isEmpty, !isJumping else { return }
        let message = await repository.addIncomingMessage()
        let wasFollowing = isAtBottom && !hasNewer

        // Append only if it directly follows what is loaded; otherwise pagination fetches it.
        if !hasNewer, let last = messages.last, message.id == last.id + 1 {
            messages.append(message)
        } else if let last = messages.last, message.id > last.id {
            hasNewer = true
        }

        if wasFollowing {
            scrollToBottomToken += 1
        } else {
            unreadCount += 1
        }
    }

    func jumpToLatest() async {
        guard !isJumping else { return }
        if hasNewer {
            isJumping = true
            defer { isJumping = false }
            guard let page = try? await repository.latestPage(limit: pageSize) else { return }
            generation += 1   // discard pages still in flight for the old window
            messages = page.messages
            hasOlder = page.hasOlder
            hasNewer = page.hasNewer
        }
        unreadCount = 0
        scrollToBottomToken += 1
    }

    func loadOlder() async {
        guard hasOlder, !isLoadingOlder, !isJumping, let first = messages.first else { return }
        isLoadingOlder = true
        defer { isLoadingOlder = false }
        let requested = generation
        do {
            let page = try await repository.messages(before: first.id, limit: pageSize)
            guard requested == generation else { return }
            messages.insert(contentsOf: page.messages, at: 0)
            hasOlder = page.hasOlder
        } catch {
            // The next scroll to the top retries.
        }
    }

    func loadNewer() async {
        guard hasNewer, !isLoadingNewer, !isJumping, let last = messages.last else { return }
        isLoadingNewer = true
        defer { isLoadingNewer = false }
        let requested = generation
        do {
            let page = try await repository.messages(after: last.id, limit: pageSize)
            guard requested == generation else { return }
            messages.append(contentsOf: page.messages)
            hasNewer = page.hasNewer
        } catch {
            // The next scroll to the bottom retries.
        }
    }
}
