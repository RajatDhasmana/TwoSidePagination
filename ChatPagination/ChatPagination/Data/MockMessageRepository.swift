import Foundation

/// In-memory database substitute. Rows are stored in chronological order.
final class MockMessageRepository: FetchMessageRepositoryProtocol {
    private var rows: [any MessageItem]
    private let pageSize: Int
    private let initialStart: Int

    init(rows: [any MessageItem] = MockMessageRepository.seed(), pageSize: Int = 12, initialStart: Int = 60) {
        precondition(pageSize > 0)
        self.rows = rows
        self.pageSize = pageSize
        self.initialStart = initialStart
    }

    func fetchMessages(_ request: MessagePageRequest) -> MessagePage {
        let count = rows.count
        let range: Range<Int>
        switch request {
        case .initial:
            let start = min(max(0, initialStart), max(0, count - pageSize))
            range = start..<min(count, start + pageSize)
        case .older(let before):
            let end = min(max(0, before), count)
            range = max(0, end - pageSize)..<end
        case .newer(let after):
            let start = min(max(0, after), count)
            range = start..<min(count, start + pageSize)
        }
        return MessagePage(items: Array(rows[range]), range: range, totalCount: count)
    }

    func insertMessage(_ message: DBMessage) {
        rows.append(SingleMessage(messages: [message]))
    }

    static func seed() -> [any MessageItem] {
        let lines = [
            "Morning! I’ve added the latest references to the board.",
            "Nice, the new direction feels much clearer.",
            "Can we review the spacing on the cards?",
            "Yep, I’ll take a look after stand-up.",
            "The updated sketches are ready whenever you are.",
            "That color combination works really well.",
            "Let’s keep the first version focused.",
            "Agreed. I’ll share a quick update here.",
            "I’ve left a few notes in the design file.",
            "Thanks! I’ll make those changes today.",
            "The preview is looking good on my phone.",
            "Great progress. Let’s revisit this tomorrow."
        ]
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        return (0..<96).map { index -> any MessageItem in
            let daysAgo = (95 - index) / 8
            let slot = index % 8
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today
            let scheduled = calendar.date(byAdding: .minute, value: 9 * 60 + slot * 37, to: day) ?? day
            // Keep the newest seed message before simulated live arrivals, at any time of day.
            let date = daysAgo == 0 ? min(scheduled, now.addingTimeInterval(Double(slot - 7) * 37 * 60)) : scheduled
            let outgoing = index % 3 == 1
            let sender = outgoing ? "You" : ["Maya", "Leo", "Nina"][(index / 3 + index % 3) % 3]
            var sequence = 0
            func makeMessage(_ body: String, type: String = "text", album: String? = nil) -> DBMessage {
                defer { sequence += 1 }
                let id = UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index * 3 + sequence))!
                return DBMessage(id: id, body: body, metadata: MetaData(height: 720, width: 1080, remoteUrl: ""),
                          messageType: type, localMediaUrl: nil, date: date, sender: sender,
                          direction: outgoing ? .outgoing : .incoming, albumID: album)
            }
            if index % 11 == 4 {
                let album = "album-\(index)"
                return CollageMessage(messages: [
                    makeMessage("Reference studies", type: "image", album: album),
                    makeMessage("", type: "image", album: album),
                    makeMessage("", type: "image", album: album)
                ])
            }
            return SingleMessage(messages: [makeMessage(lines[index % lines.count])])
        }
    }
}
