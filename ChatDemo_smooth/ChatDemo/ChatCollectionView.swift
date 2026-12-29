import SwiftUI
import UIKit

struct ChatCollectionView: UIViewRepresentable {
    let rows: [ChatRow]
    let scrollCommand: ScrollCommand?
    let onTap: (any MessageItem, DBMessage) -> Void
    let onReply: (any MessageItem) -> Void
    let onLongPress: (DBMessage) -> Void
    let onNearTop: () -> Void
    let onNearBottom: () -> Void
    let onAtBottom: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UICollectionView {
        var config = UICollectionLayoutListConfiguration(appearance: .plain)
        config.showsSeparators = false
        config.headerMode = .supplementary   // plain lists pin section headers
        config.headerTopPadding = 0
        // Swipe left to reveal Reply on the right.
        config.trailingSwipeActionsConfigurationProvider = { [weak coordinator = context.coordinator] path in
            coordinator?.replyActions(at: path)
        }
        let view = UICollectionView(frame: .zero,
            collectionViewLayout: UICollectionViewCompositionalLayout.list(using: config))
        view.allowsSelection = false
        view.delegate = context.coordinator
        context.coordinator.attach(to: view)
        return view
    }

    func updateUIView(_ view: UICollectionView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.update(view)
    }

    @MainActor
    final class Coordinator: NSObject, UICollectionViewDelegate {
        var parent: ChatCollectionView
        private var dataSource: UICollectionViewDiffableDataSource<Date, String>!
        private var rowsById: [String: ChatRow] = [:]
        private var lastToken = 0
        private var isApplying = false

        init(_ parent: ChatCollectionView) { self.parent = parent }

        func attach(to view: UICollectionView) {
            let cell = UICollectionView.CellRegistration<UICollectionViewListCell, String> { [unowned self] cell, _, id in
                guard let row = rowsById[id] else { return }
                cell.contentConfiguration = UIHostingConfiguration { MessageRow(row: row,
                               onTap: { [weak self] in self?.parent.onTap(row.item, $0) },
                               onLongPress: { [weak self] in self?.parent.onLongPress($0) })
                }
                    .margins(.horizontal, 16)
                    .margins(.vertical, 4)
                cell.backgroundConfiguration = .clear()
            }
            dataSource = .init(collectionView: view) { view, indexPath, id in
                view.dequeueConfiguredReusableCell(using: cell, for: indexPath, item: id)
            }
            let header = UICollectionView.SupplementaryRegistration<UICollectionViewListCell>(
                elementKind: UICollectionView.elementKindSectionHeader) { [unowned self] view, _, indexPath in
                guard let day = dataSource.sectionIdentifier(for: indexPath.section) else { return }
                view.contentConfiguration = UIHostingConfiguration { DateHeader(date: day) }
                view.backgroundConfiguration = .clear()
            }
            dataSource.supplementaryViewProvider = { view, _, indexPath in
                view.dequeueConfiguredReusableSupplementary(using: header, for: indexPath)
            }
        }

        /// "ReplyIcon" from Assets.xcassets, sized to 36 pt and kept in its own colours.
        private static let replyImage: UIImage? = {
            guard let source = UIImage(named: "ReplyIcon") else { return nil }
            let size = CGSize(width: 36, height: 36)
            let image = UIGraphicsImageRenderer(size: size).image { _ in
                source.draw(in: CGRect(origin: .zero, size: size))
            }.withRenderingMode(.alwaysOriginal)
            image.accessibilityLabel = "Reply"
            return image
        }()

        func replyActions(at path: IndexPath) -> UISwipeActionsConfiguration? {
            guard let id = dataSource.itemIdentifier(for: path), let row = rowsById[id] else { return nil }
            let reply = UIContextualAction(style: .normal, title: nil) { [weak self] _, _, done in
                self?.parent.onReply(row.item)
                done(true)
            }
            reply.image = Self.replyImage
            reply.backgroundColor = .systemBackground   // no coloured block behind the image
            return UISwipeActionsConfiguration(actions: [reply])
        }

        func update(_ view: UICollectionView) {
            let ids = parent.rows.map(\.id)
            let oldIds = dataSource.snapshot().itemIdentifiers
            // Rows whose content changed: date header moved, or album grew.
            let changed = parent.rows.filter { new in
                guard let old = rowsById[new.id] else { return false }
                return old.header != new.header || old.isHighlighted != new.isHighlighted || old.item.messages.count != new.item.messages.count
            }.map(\.id)
            rowsById = Dictionary(uniqueKeysWithValues: parent.rows.map { ($0.id, $0) })

            var replaced = false
            if ids != oldIds || !changed.isEmpty {
                // Remember where a visible row's bottom edge sits on screen.
                let anchor = view.indexPathsForVisibleItems.sorted().lazy.compactMap { path -> (String, CGFloat)? in
                    guard let id = self.dataSource.itemIdentifier(for: path),
                          self.rowsById[id] != nil,
                          let frame = view.layoutAttributesForItem(at: path)?.frame else { return nil }
                    return (id, frame.maxY - view.contentOffset.y)
                }.first
                replaced = !oldIds.isEmpty && anchor == nil

                var snapshot = NSDiffableDataSourceSnapshot<Date, String>()
                for row in parent.rows {   // a row with a header starts a new day
                    if let day = row.header { snapshot.appendSections([day]) }
                    snapshot.appendItems([row.id])
                }
                snapshot.reconfigureItems(changed)

                isApplying = true
                dataSource.apply(snapshot, animatingDifferences: false)
                view.layoutIfNeeded()
                if let (id, distance) = anchor,
                   let path = dataSource.indexPath(for: id),
                   let frame = view.layoutAttributesForItem(at: path)?.frame {
                    view.contentOffset.y = frame.maxY - distance
                }
                isApplying = false
            }

            perform(parent.scrollCommand, in: view, replaced: replaced)
            DispatchQueue.main.async { [weak self, weak view] in
                if let self, let view { self.reportBottom(view) }
            }
        }

        private func perform(_ command: ScrollCommand?, in view: UICollectionView, replaced: Bool) {
            guard let command, command.token != lastToken, view.bounds.height > 0 else { return }
            let id: String?
            let position: UICollectionView.ScrollPosition
            switch command.target {
            case .bottom:
                id = parent.rows.last?.id
                position = .bottom
            case .message(let messageId):   // may sit inside a collage
                id = parent.rows.first { $0.item.messages.contains { $0.id == messageId } }?.id
                position = .centeredVertically
            }
            guard let id, let path = dataSource.indexPath(for: id) else { return }
            lastToken = command.token
            let animated = command.animated && !replaced
            view.scrollToItem(at: path, at: position, animated: animated)
            if !animated {   // second pass after real cell heights are measured
                view.layoutIfNeeded()
                view.scrollToItem(at: path, at: position, animated: false)
            }
        }

        private func distanceFromBottom(_ view: UIScrollView) -> CGFloat {
            view.contentSize.height + view.adjustedContentInset.bottom
                - view.contentOffset.y - view.bounds.height
        }

        private func reportBottom(_ view: UIScrollView) {
            parent.onAtBottom(distanceFromBottom(view) < 40)
        }

        func scrollViewDidScroll(_ view: UIScrollView) {
            guard !isApplying else { return }
            DispatchQueue.main.async { [weak self, weak view] in
                if let self, let view { self.reportBottom(view) }
            }
            guard view.isDragging || view.isDecelerating else { return }   // user scrolls only
            let prefetchDistance = view.bounds.height * 3   // load well before the edge
            if view.contentOffset.y + view.adjustedContentInset.top < prefetchDistance { parent.onNearTop() }
            if distanceFromBottom(view) < prefetchDistance { parent.onNearBottom() }
        }
    }
}
