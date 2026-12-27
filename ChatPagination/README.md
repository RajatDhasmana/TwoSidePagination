# Chat Pagination

An iOS 17+ SwiftUI chat demo with bidirectional history pagination, grouped dates, text and collage messages, and simulated incoming messages.

## Run

1. Open `ChatPagination.xcodeproj` in Xcode 15 or later.
2. Select the **ChatPagination** scheme and an iOS 17+ simulator or device.
3. Run. For a physical device, select your signing team in the target's Signing & Capabilities settings.

## Try the demo

- The list opens at the top of a window of history. Scroll toward the top to automatically load earlier messages, or toward the bottom to automatically load newer messages. Paging starts within 140 points of either loaded edge. Older pages are inserted after scrolling settles to keep the visible messages stable.
- Tap **Add demo message** while viewing history. The bottom-right button displays the unread count.
- Tap the bottom-right button to load through the latest message and scroll to it. The unread count clears on arrival.
- At the latest end, adding a message follows the conversation automatically.

## Structure

- `Models/ChatModels.swift` contains the requested message types and repository protocol, plus page cursors and display metadata.
- `Data/MockMessageRepository.swift` provides an in-memory chronological store with 96 seeded message items. Collages remain intact across page boundaries.
- `ViewModels/ChatListViewModel.swift` manages the loaded range, date groups, and unread state.
- `Views/` contains the SwiftUI list, message bubbles, locally drawn collage artwork, and a native scroll bridge. The bridge detects scroll direction using the actual content offset and preserves the visible position when prepending history.
- `ChatPaginationTests/` contains XCTest coverage for paging, ordering, collages, empty storage, and unread handling.
- `ChatPaginationUITests/` exercises automatic scrolling in both directions, prepend position preservation, and jumping to unread messages.

The repository is synchronous and in memory for this demo. Cursors are item offsets and assume an append-only store. The demo measures an eager SwiftUI stack to preserve scroll offsets precisely. For large histories, use a virtualized list, stable keyset cursors, and asynchronous database queries.

## Verification

The app and tests were built with Xcode 16.2. The unit tests and scrolling UI tests were run on an iPhone 15 Pro simulator with iOS 17.5.

In Xcode, use **Product > Test** to run the XCTest target on an available simulator.
