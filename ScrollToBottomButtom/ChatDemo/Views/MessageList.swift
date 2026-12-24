import SwiftUI
import UIKit

/// Inverted UICollectionView: item 0 is the newest message, drawn at the bottom.
/// Older messages are appended to the data; newer ones are inserted at index 0.
struct MessageList: UIViewRepresentable {
    let messages: [Message]
    let scrollToBottomToken: Int
    let onAtBottomChange: (Bool) -> Void
    let onNearTop: () -> Void
    let onNearBottom: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UICollectionView {
        let size = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1),
                                          heightDimension: .estimated(60))
        let group = NSCollectionLayoutGroup.vertical(layoutSize: size,
                                                     subitems: [NSCollectionLayoutItem(layoutSize: size)])
        let section = NSCollectionLayoutSection(group: group)
        section.interGroupSpacing = 8
        section.contentInsets = .init(top: 8, leading: 16, bottom: 8, trailing: 16)

        let view = UICollectionView(frame: .zero,
                                    collectionViewLayout: UICollectionViewCompositionalLayout(section: section))
        view.alwaysBounceVertical = true
        view.transform = CGAffineTransform(scaleX: 1, y: -1)   // invert the list
        view.contentInsetAdjustmentBehavior = .never
        view.scrollsToTop = false   // "top" would be the visual bottom
        view.delegate = context.coordinator
        context.coordinator.configure(view)
        return view
    }

    func updateUIView(_ view: UICollectionView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.prepareForScrollRequest()
        context.coordinator.apply(messages, to: view)
        context.coordinator.scrollToBottomIfRequested(view)
    }

    @MainActor
    final class Coordinator: NSObject, UICollectionViewDelegate {
        var parent: MessageList
        private var byID: [Int: Message] = [:]
        private var ids: [Int] = []
        private var dataSource: UICollectionViewDiffableDataSource<Int, Int>?

        private var handledToken = 0
        private var isAtBottom = true
        private var isAutoScrolling = false

        /// Stops a brief "not at bottom" report while following a new message.
        func prepareForScrollRequest() {
            if parent.scrollToBottomToken != handledToken { isAutoScrolling = true }
        }

        init(_ parent: MessageList) { self.parent = parent }

        func scrollToBottomIfRequested(_ view: UICollectionView) {
            guard parent.scrollToBottomToken != handledToken else { return }
            handledToken = parent.scrollToBottomToken
            // Inverted: the content's start is the visual bottom.
            let target = CGPoint(x: 0, y: -view.contentInset.top)
            if abs(view.contentOffset.y - target.y) < 1 {
                finishAutoScroll(view)
            } else {
                view.setContentOffset(target, animated: true)
            }
        }

        private func finishAutoScroll(_ scrollView: UIScrollView) {
            isAutoScrolling = false
            reportPosition(scrollView)
        }

        func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
            finishAutoScroll(scrollView)
        }

        func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
            finishAutoScroll(scrollView)
        }

        private func reportPosition(_ scrollView: UIScrollView) {
            guard !isAutoScrolling else { return }
            let atBottom = scrollView.contentOffset.y + scrollView.contentInset.top < 50
            guard atBottom != isAtBottom else { return }
            isAtBottom = atBottom
            // Deferred: this can be called while SwiftUI is updating the view.
            Task { parent.onAtBottomChange(atBottom) }
        }

        func configure(_ view: UICollectionView) {
            let cell = UICollectionView.CellRegistration<UICollectionViewCell, Int> { [weak self] cell, _, id in
                guard let message = self?.byID[id] else { return }
                cell.contentConfiguration = UIHostingConfiguration {
                    MessageBubble(message: message)
                        .scaleEffect(x: 1, y: -1)   // flip each row back upright
                }
                .margins(.all, 0)
            }
            dataSource = UICollectionViewDiffableDataSource(collectionView: view) { view, indexPath, id in
                view.dequeueConfiguredReusableCell(using: cell, for: indexPath, item: id)
            }
        }

        func apply(_ messages: [Message], to view: UICollectionView) {
            let newIDs: [Int] = messages.reversed().map(\.id)
            guard newIDs != ids, let dataSource else { return }

            let isFirstPage = ids.isEmpty

            // Before inserting newer messages at index 0, remember where the first visible message sits on screen.
            var anchor: (id: Int, offset: CGFloat)?
            if ids.first != newIDs.first,
               let path = view.indexPathsForVisibleItems.min(),
               let id = dataSource.itemIdentifier(for: path),
               let frame = view.layoutAttributesForItem(at: path)?.frame {
                anchor = (id, frame.minY - view.contentOffset.y)
            }

            ids = newIDs
            byID = Dictionary(uniqueKeysWithValues: messages.map { ($0.id, $0) })
            var snapshot = NSDiffableDataSourceSnapshot<Int, Int>()
            snapshot.appendSections([0])
            snapshot.appendItems(newIDs)
            dataSource.apply(snapshot, animatingDifferences: false)

            // Put that message back in exactly the same place.
            if let anchor, let path = dataSource.indexPath(for: anchor.id) {
                view.layoutIfNeeded()
                if let frame = view.layoutAttributesForItem(at: path)?.frame {
                    view.contentOffset.y = frame.minY - anchor.offset
                }
            }

            view.layoutIfNeeded()
            // Short chats still sit at the top of the screen (content "top" is the visual bottom).
            view.contentInset.top = max(0, view.bounds.height - view.contentSize.height)

            // Open with the oldest message of the first page at the top.
            if isFirstPage, !newIDs.isEmpty {
                let oldest = IndexPath(item: newIDs.count - 1, section: 0)
                view.scrollToItem(at: oldest, at: .bottom, animated: false)
                view.layoutIfNeeded()   // real cell heights replace the estimates
                view.scrollToItem(at: oldest, at: .bottom, animated: false)
            }
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            reportPosition(scrollView)
            // Only user scrolling paginates.
            guard scrollView.isDragging || scrollView.isDecelerating else { return }
            let inset = scrollView.adjustedContentInset
            let fromTop = scrollView.contentOffset.y + inset.top
            let fromBottom = scrollView.contentSize.height + inset.bottom
                - scrollView.contentOffset.y - scrollView.bounds.height
            // Inverted: the content's start is the visual bottom.
            if fromTop < 300 { parent.onNearBottom() }      // newer
            if fromBottom < 300 { parent.onNearTop() }      // older
        }
    }
}
