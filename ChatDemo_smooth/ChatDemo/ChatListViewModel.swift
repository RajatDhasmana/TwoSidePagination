import SwiftUI

struct ChatRow: Identifiable {
    let id: String
    let item: any MessageItem
    let header: Date?
    let isHighlighted: Bool
}

struct ScrollCommand: Equatable {
    enum Target: Equatable { case bottom, message(String) }
    let token: Int
    let target: Target
    let animated: Bool
}

@MainActor @Observable
final class ChatListViewModel {
    var groups: [MessageGroup] = []
    var fetchMessageRepository: FetchMessageRepositoryProtocol

    private(set) var unreadCount = 0
    private(set) var isLoadingOlder = false
    private(set) var isLoadingNewer = false
    private(set) var hasMoreOlder = false
    private(set) var hasMoreNewer = false
    private(set) var scrollCommand: ScrollCommand?
    private var highlightedId: String?
    var isAtBottom = false

    private var messages: [DBMessage] = [] { didSet { rebuildGroups() } }
    private var latestKnownDate = Date.distantPast
    @ObservationIgnored private var itemIds: [String: String] = [:]   // first message id -> item id
    private var generation = 0   // discards results fetched for a replaced window

    init(fetchMessageRepository: FetchMessageRepositoryProtocol) {
        self.fetchMessageRepository = fetchMessageRepository
    }

    var rows: [ChatRow] {
        groups.flatMap { group in
            group.messages.enumerated().map { index, item in
                ChatRow(id: item.id, item: item,
                        header: index == 0 ? group.date : nil,
                        isHighlighted: item.messages.contains { $0.id == highlightedId })
            }
        }
    }

    func loadInitial() async {
        guard messages.isEmpty else { return }
        let page = await fetchMessageRepository.fetchMessages(.latest)
        apply(page)
        isAtBottom = true
        scroll(to: .bottom, animated: false)
    }

    func loadOlder() async {
        guard hasMoreOlder, !isLoadingOlder, let first = messages.first else { return }
        isLoadingOlder = true
        defer { isLoadingOlder = false }
        let current = generation
        let page = await fetchMessageRepository.fetchMessages(.older(than: first.id))
        guard current == generation else { return }
        messages.insert(contentsOf: page.messages, at: 0)
        hasMoreOlder = page.hasOlder
    }

    func loadNewer() async {
        guard hasMoreNewer, !isLoadingNewer, let last = messages.last else { return }
        isLoadingNewer = true
        defer { isLoadingNewer = false }
        let current = generation
        let page = await fetchMessageRepository.fetchMessages(.newer(than: last.id))
        guard current == generation else { return }
        messages.append(contentsOf: page.messages)
        hasMoreNewer = page.hasNewer || latestKnownDate > (messages.last?.date ?? .distantPast)
    }

    func receiveDummyMessage() async {
        let message = await fetchMessageRepository.insertDummyMessage()
        latestKnownDate = max(latestKnownDate, message.date)
        let follow = isAtBottom && !hasMoreNewer
        if !follow { unreadCount += 1 }
        // If newer pages are still unloaded, appending here would leave a gap.
        if !hasMoreNewer, !messages.contains(where: { $0.id == message.id }) {
            messages.append(message)
            if follow { scroll(to: .bottom) }
        }
    }

    func jumpToBottom() async {
        if hasMoreNewer {
            let current = generation
            let page = await fetchMessageRepository.fetchMessages(.latest)
            guard current == generation else { return }
            apply(page)
        }
        unreadCount = 0
        scroll(to: .bottom)
    }

    /// Centres a message, loading the window around it first if needed.
    func jump(to id: String) async {
        if !messages.contains(where: { $0.id == id }) {
            let current = generation
            let page = await fetchMessageRepository.fetchMessages(.around(id))
            guard current == generation, page.messages.contains(where: { $0.id == id }) else { return }
            apply(page)
        }
        isAtBottom = false
        highlightedId = id
        scroll(to: .message(id))
        try? await Task.sleep(for: .seconds(1.5))
        if highlightedId == id { highlightedId = nil }
    }

    private func scroll(to target: ScrollCommand.Target, animated: Bool = true) {
        scrollCommand = ScrollCommand(token: (scrollCommand?.token ?? 0) + 1,
                                      target: target, animated: animated)
    }

    func reachedBottom(_ atBottom: Bool) {
        let value = atBottom && !hasMoreNewer
        if isAtBottom != value { isAtBottom = value }
        if value && unreadCount != 0 { unreadCount = 0 }
    }

    private func apply(_ page: MessagePage) {
        generation += 1
        messages = page.messages
        hasMoreOlder = page.hasOlder
        hasMoreNewer = page.hasNewer
        latestKnownDate = max(latestKnownDate, page.messages.last?.date ?? .distantPast)
    }

    private func rebuildGroups() {
        let days = Dictionary(grouping: messages) { Calendar.current.startOfDay(for: $0.date) }
        groups = days.keys.sorted().map { day in
            var items: [MessageItem] = []
            for message in days[day]! {
                if message.messageType == "image",
                   let last = items.last, last.messages[0].messageType == "image" {
                    items[items.count - 1] = CollageMessage(id: last.id, messages: last.messages + [message])
                } else {
                    let id = itemIds[message.id] ?? UUID().uuidString
                    itemIds[message.id] = id   // same id on every rebuild
                    items.append(SingleMessage(id: id, messages: [message]))
                }
            }
            return MessageGroup(messages: items, date: day)
        }
    }
}
