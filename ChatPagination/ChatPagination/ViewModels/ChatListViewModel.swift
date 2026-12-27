import Foundation
import Combine

@MainActor
final class ChatListViewModel: ObservableObject {
    @Published private(set) var groups: [MessageGroup] = []
    @Published private(set) var hasOlder = false
    @Published private(set) var hasNewer = false
    @Published private(set) var unreadCount = 0
    @Published private(set) var revision = 0

    let fetchMessageRepository: any FetchMessageRepositoryProtocol
    private var items: [any MessageItem] = []
    private var range = 0..<0
    private var totalCount = 0
    private(set) var isAtLatest = false

    init(fetchMessageRepository: any FetchMessageRepositoryProtocol) {
        self.fetchMessageRepository = fetchMessageRepository
        let page = fetchMessageRepository.fetchMessages()
        items = page.items
        range = page.range
        totalCount = page.totalCount
        publish()
    }

    func loadOlder() {
        guard hasOlder else { return }
        let page = fetchMessageRepository.fetchMessages(.older(before: range.lowerBound))
        items.insert(contentsOf: page.items, at: 0)
        range = page.range.lowerBound..<range.upperBound
        totalCount = page.totalCount
        publish()
    }

    func loadNewer() {
        guard hasNewer else { return }
        let page = fetchMessageRepository.fetchMessages(.newer(after: range.upperBound))
        items.append(contentsOf: page.items)
        range = range.lowerBound..<page.range.upperBound
        totalCount = page.totalCount
        publish()
    }

    func loadThroughLatest() {
        while hasNewer {
            let previousEnd = range.upperBound
            loadNewer()
            if range.upperBound <= previousEnd { break }
        }
    }

    func updateAtLatest(_ value: Bool) {
        isAtLatest = value && !hasNewer
        if isAtLatest && unreadCount > 0 { unreadCount = 0 }
    }

    func addDummyMessage() {
        let shouldFollow = isAtLatest && !hasNewer
        let message = DBMessage(body: "New demo message at \(Date.now.formatted(date: .omitted, time: .shortened)).",
                                metadata: MetaData(height: 0, width: 0, remoteUrl: ""),
                                messageType: "text", localMediaUrl: nil, date: .now,
                                sender: "Maya", direction: .incoming)
        fetchMessageRepository.insertMessage(message)
        totalCount += 1
        if range.upperBound == totalCount - 1 {
            items.append(SingleMessage(messages: [message]))
            range = range.lowerBound..<totalCount
        }
        if !shouldFollow { unreadCount += 1 }
        publish()
    }

    var lastMessageID: UUID? { items.last?.messages.first?.id }

    private func publish() {
        hasOlder = range.lowerBound > 0
        hasNewer = range.upperBound < totalCount
        if hasNewer { isAtLatest = false }
        let calendar = Calendar.current
        var result: [MessageGroup] = []
        for item in items {
            guard let date = item.messages.first?.date else { continue }
            let day = calendar.startOfDay(for: date)
            if result.last?.date == day {
                result[result.count - 1].messages.append(item)
            } else {
                result.append(MessageGroup(messages: [item], date: day))
            }
        }
        groups = result
        revision += 1
    }
}
