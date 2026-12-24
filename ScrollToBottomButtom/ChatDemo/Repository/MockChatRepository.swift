import Foundation

/// In-memory stand-in for a database table ordered by `id`.
actor MockChatRepository: ChatRepository {
    private var table: [Message]
    private let lastReadIndex: Int
    private let delay: Duration

    init(count: Int = 500, lastReadIndex: Int = 250, delay: Duration = .milliseconds(600)) {
        let samples = [
            "Hey!", "How is the build going?", "Pushed the fix.",
            "Can you review my PR when you get a chance? It touches the pagination logic.",
            "Sure.", "Let's sync after lunch."
        ]
        let start = Date.now.addingTimeInterval(Double(-count * 60))
        table = (0..<count).map { i in
            Message(id: i,
                    text: "#\(i)  \(samples[i % samples.count])",
                    isMine: i % 3 == 0,
                    sentAt: start.addingTimeInterval(Double(i * 60)))
        }
        self.lastReadIndex = min(max(lastReadIndex, 0), max(count - 1, 0))
        self.delay = delay
    }

    func initialPage(limit: Int) async throws -> MessagePage {
        try await Task.sleep(for: delay)
        return page(lastReadIndex ..< lastReadIndex + limit)
    }

    func addIncomingMessage() -> Message {
        let id = table.count
        let message = Message(id: id, text: "#\(id)  New message", isMine: false, sentAt: .now)
        table.append(message)
        return message
    }

    func latestPage(limit: Int) async throws -> MessagePage {
        try await Task.sleep(for: delay)
        return page(table.count - limit ..< table.count)
    }

    func messages(before id: Int, limit: Int) async throws -> MessagePage {
        try await Task.sleep(for: delay)
        return page(id - limit ..< id)          // WHERE id < ? (ids are contiguous here)
    }

    func messages(after id: Int, limit: Int) async throws -> MessagePage {
        try await Task.sleep(for: delay)
        return page(id + 1 ..< id + 1 + limit)  // WHERE id > ?
    }

    private func page(_ range: Range<Int>) -> MessagePage {
        let r = range.clamped(to: table.indices)
        return MessagePage(messages: Array(table[r]),
                           hasOlder: r.lowerBound > 0,
                           hasNewer: r.upperBound < table.count)
    }
}
