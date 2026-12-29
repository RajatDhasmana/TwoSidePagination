import Foundation

enum PageRequest: Sendable {
    case around(String), older(than: String), newer(than: String), latest
}

struct MessagePage: Sendable {
    let messages: [DBMessage]   // oldest first
    let hasOlder: Bool
    let hasNewer: Bool
}

protocol FetchMessageRepositoryProtocol: Sendable {
    func fetchMessages(_ request: PageRequest) async -> MessagePage
    func insertDummyMessage() async -> DBMessage
    func messageId(number: Int) async -> String?   // demo "Jump" menu only
}

/// In-memory stand-in for a database table ordered by id.
actor MockMessageRepository: FetchMessageRepositoryProtocol {
    private let pageSize = 40   // multiple of 20 keeps mock albums whole
    private var table: [DBMessage] = (0..<300).map {
        // Ids 8...10 of every 20 form an album, so a collage never splits across pages.
        let isImage = (8...10).contains($0 % 20) || $0 % 20 == 15
        return MockMessageRepository.make(number: $0, isImage: isImage,
            date: Date().addingTimeInterval(Double($0 - 300) * 1200))
    }

    func fetchMessages(_ request: PageRequest) async -> MessagePage {
        try? await Task.sleep(for: .milliseconds(50))   // closer to a local database read)
        let count = table.count
        let range: Range<Int>
        switch request {
        case .around(let id):
            let i = index(of: id)
            range = i.map { max($0 - pageSize, 0)..<min($0 + pageSize, count) } ?? 0..<0
        case .older(let id):
            let i = index(of: id) ?? 0
            range = max(i - pageSize, 0)..<i
        case .newer(let id):
            let i = index(of: id).map { $0 + 1 } ?? count
            range = i..<min(i + pageSize, count)
        case .latest:           range = max(count - pageSize * 2, 0)..<count
        }
        return MessagePage(messages: Array(table[range]),
                           hasOlder: range.lowerBound > 0,
                           hasNewer: range.upperBound < count)
    }

    func insertDummyMessage() -> DBMessage {
        let message = Self.make(number: table.count, isImage: false, date: Date())
        table.append(message)
        return message
    }

    func messageId(number: Int) -> String? {
        table.indices.contains(number) ? table[number].id : nil
    }

    private func index(of id: String) -> Int? { table.firstIndex { $0.id == id } }

    private static func make(number: Int, isImage: Bool, date: Date) -> DBMessage {
        let texts = ["Hey!", "Did you check the latest build?",
                     "Yes, pagination looks good. Let's test it with a longer history before the demo.",
                     "Sure 👍"]
        return DBMessage(id: UUID().uuidString, date: date, isOutgoing: (number / 4) % 2 == 0,
            body: isImage ? "" : "#\(number)  \(texts[number % texts.count])",
            metadata: MetaData(height: isImage ? 300 : 0, width: isImage ? 400 : 0,
                               remoteUrl: isImage ? "https://picsum.photos/seed/\(number)/400/300" : ""),
            messageType: isImage ? "image" : "text")
    }
}
