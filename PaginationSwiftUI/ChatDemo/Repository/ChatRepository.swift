import Foundation

protocol ChatRepository: Sendable {
    /// Page starting at the last-read message.
    func initialPage(limit: Int) async throws -> MessagePage
    func latestPage(limit: Int) async throws -> MessagePage
    /// Dummy: stores a new incoming message and returns it.
    func addIncomingMessage() async -> Message
    func messages(before id: Int, limit: Int) async throws -> MessagePage
    func messages(after id: Int, limit: Int) async throws -> MessagePage
}
