import Foundation

struct MessageGroup {
    var messages: [MessageItem]
    var date: Date
}

protocol MessageItem {
    var id: String { get }
    var messages: [DBMessage] { get set }
}

struct SingleMessage: MessageItem { let id: String; var messages: [DBMessage] }
struct CollageMessage: MessageItem { let id: String; var messages: [DBMessage] }

struct DBMessage: Sendable {
    // Added: stable identity/cursor, timestamp for grouping, sender side.
    let id: String   // random UUID; ordering comes from date
    let date: Date
    let isOutgoing: Bool
    var body: String
    var metadata: MetaData
    var messageType: String   // "text" or "image"
    var localMediaUrl: String?
}

struct MetaData: Sendable {
    let height: CGFloat
    let width: CGFloat
    let remoteUrl: String
}
