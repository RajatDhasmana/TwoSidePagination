import XCTest
@testable import ChatPagination

final class ChatPaginationTests: XCTestCase {
    @MainActor
    func testPaginationInBothDirectionsKeepsChronologicalOrder() {
        let model = ChatListViewModel(fetchMessageRepository: MockMessageRepository())
        XCTAssertTrue(model.hasOlder)
        XCTAssertTrue(model.hasNewer)
        let initialFirst = model.groups.first?.messages.first?.messages.first?.date
        let initialLast = model.groups.last?.messages.last?.messages.first?.date

        model.loadOlder()
        XCTAssertLessThan(model.groups.first!.messages.first!.messages.first!.date, initialFirst!)
        model.loadNewer()
        XCTAssertGreaterThan(model.groups.last!.messages.last!.messages.first!.date, initialLast!)
        let dates = model.groups.flatMap { $0.messages }.compactMap { $0.messages.first?.date }
        XCTAssertEqual(dates, dates.sorted())
        XCTAssertEqual(Set(dates).count, dates.count)
    }

    @MainActor
    func testUnreadWhileHistoryIsOpenAndClearAtLatest() {
        let model = ChatListViewModel(fetchMessageRepository: MockMessageRepository())
        model.updateAtLatest(true)
        XCTAssertFalse(model.isAtLatest)
        model.addDummyMessage()
        model.addDummyMessage()
        XCTAssertEqual(model.unreadCount, 2)
        model.loadThroughLatest()
        XCTAssertFalse(model.hasNewer)
        XCTAssertEqual(model.unreadCount, 2)
        model.updateAtLatest(true)
        XCTAssertEqual(model.unreadCount, 0)
        XCTAssertTrue(model.isAtLatest)
    }

    @MainActor
    func testIncomingAtLatestAppendsWithoutUnread() {
        let model = ChatListViewModel(fetchMessageRepository: MockMessageRepository())
        model.loadThroughLatest()
        model.updateAtLatest(true)
        let previousID = model.lastMessageID
        model.addDummyMessage()
        XCTAssertNotEqual(model.lastMessageID, previousID)
        XCTAssertEqual(model.unreadCount, 0)
        XCTAssertFalse(model.hasNewer)
    }

    func testPagesDoNotSplitCollagesAndClampCursors() {
        let repository = MockMessageRepository(pageSize: 1, initialStart: 4)
        let page = repository.fetchMessages()
        XCTAssertEqual(page.range, 4..<5)
        XCTAssertTrue(page.items.first is CollageMessage)
        XCTAssertEqual(page.items.first?.messages.count, 3)
        XCTAssertTrue(repository.fetchMessages(.older(before: -1)).items.isEmpty)
        XCTAssertTrue(repository.fetchMessages(.newer(after: Int.max)).items.isEmpty)
    }

    @MainActor
    func testEmptyRepository() {
        let model = ChatListViewModel(fetchMessageRepository: MockMessageRepository(rows: []))
        XCTAssertTrue(model.groups.isEmpty)
        XCTAssertFalse(model.hasOlder)
        XCTAssertFalse(model.hasNewer)
        model.updateAtLatest(true)
        model.addDummyMessage()
        XCTAssertNotNil(model.lastMessageID)
    }
}
