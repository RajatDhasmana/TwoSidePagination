import Foundation

struct Message: Identifiable, Equatable, Sendable {
    let id: Int          // increasing sequence number, also used as the cursor
    let text: String
    let isMine: Bool
    let sentAt: Date
}

struct MessagePage: Sendable {
    let messages: [Message]   // always oldest -> newest
    let hasOlder: Bool
    let hasNewer: Bool
}
