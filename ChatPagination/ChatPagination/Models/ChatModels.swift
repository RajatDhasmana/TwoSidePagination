import Foundation
import CoreGraphics

struct MetaData: Equatable {
    let height: CGFloat
    let width: CGFloat
    let remoteUrl: String
}

enum MessageDirection {
    case incoming
    case outgoing
}

struct DBMessage: Identifiable, Equatable {
    var id: UUID = UUID()
    var body: String
    var metadata: MetaData
    var messageType: String
    var localMediaUrl: String?
    var date: Date
    var sender: String
    var direction: MessageDirection
    var albumID: String? = nil
}

protocol MessageItem {
    var messages: [DBMessage] { get set }
}

struct SingleMessage: MessageItem {
    var messages: [DBMessage]
}

struct CollageMessage: MessageItem {
    var messages: [DBMessage]
}

struct MessageGroup {
    var messages: [any MessageItem]
    var date: Date
}

// Cursors are item offsets. A collage occupies one offset, so pages never split it.
enum MessagePageRequest: Equatable {
    case initial
    case older(before: Int)
    case newer(after: Int)
}

struct MessagePage {
    var items: [any MessageItem]
    var range: Range<Int>
    var totalCount: Int
}

protocol FetchMessageRepositoryProtocol {
    func fetchMessages() -> MessagePage
    func fetchMessages(_ request: MessagePageRequest) -> MessagePage
    func insertMessage(_ message: DBMessage)
}

extension FetchMessageRepositoryProtocol {
    func fetchMessages() -> MessagePage { fetchMessages(.initial) }
}
