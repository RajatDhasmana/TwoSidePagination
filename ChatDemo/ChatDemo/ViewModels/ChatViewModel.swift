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
    private var hasNewer = true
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

    func loadOlder() async {
        guard hasOlder, !isLoadingOlder, let first = messages.first else { return }
        isLoadingOlder = true
        defer { isLoadingOlder = false }
        do {
            let page = try await repository.messages(before: first.id, limit: pageSize)
            messages.insert(contentsOf: page.messages, at: 0)
            hasOlder = page.hasOlder
        } catch {
            // The next scroll to the top retries.
        }
    }

    func loadNewer() async {
        guard hasNewer, !isLoadingNewer, let last = messages.last else { return }
        isLoadingNewer = true
        defer { isLoadingNewer = false }
        do {
            let page = try await repository.messages(after: last.id, limit: pageSize)
            messages.append(contentsOf: page.messages)
            hasNewer = page.hasNewer
        } catch {
            // The next scroll to the bottom retries.
        }
    }
}
