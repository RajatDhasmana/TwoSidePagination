import SwiftUI
import UIKit

/// Hosts SwiftUI message content in a native scroll view so paging uses the
/// actual content offset and prepending can preserve the visible position.
struct ChatScrollView<Content: View>: UIViewControllerRepresentable {
    let revision: Int
    let firstMessageID: UUID?
    let hasOlder: Bool
    let hasNewer: Bool
    let jumpRequest: Int
    let onOlder: () -> Void
    let onNewer: () -> Void
    let onAtBottom: (Bool) -> Void
    @ViewBuilder let content: () -> Content

    func makeUIViewController(context: Context) -> ChatScrollController<Content> {
        let controller = ChatScrollController(content: content())
        controller.apply(self)
        return controller
    }

    func updateUIViewController(_ controller: ChatScrollController<Content>, context: Context) {
        controller.apply(self)
    }
}

@MainActor
final class ChatScrollController<Content: View>: UIViewController, UIScrollViewDelegate {
    private let scroll = UIScrollView()
    private let hosting: UIHostingController<Content>
    private var heightConstraint: NSLayoutConstraint?
    private var revision: Int?
    private var firstMessageID: UUID?
    private var jumpRequest = 0
    private var hasOlder = false
    private var hasNewer = false
    private var onOlder: (() -> Void)?
    private var onNewer: (() -> Void)?
    private var onAtBottom: ((Bool) -> Void)?
    private var lastOffset: CGFloat = 0
    private var measuredWidth: CGFloat = 0
    private var applyingLayout = false
    private var pendingPage = false
    private var positionUpdateScheduled = false
    private var pendingOlder = false

    init(content: Content) {
        hosting = UIHostingController(rootView: content)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        scroll.backgroundColor = .clear
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.alwaysBounceVertical = true
        scroll.showsVerticalScrollIndicator = true
        scroll.accessibilityIdentifier = "chatScroll"
        scroll.delegate = self
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: view.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        addChild(hosting)
        hosting.view.backgroundColor = .clear
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(hosting.view)
        let height = hosting.view.heightAnchor.constraint(equalToConstant: 1)
        heightConstraint = height
        NSLayoutConstraint.activate([
            hosting.view.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            hosting.view.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            hosting.view.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            height
        ])
        hosting.didMove(toParent: self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let width = scroll.bounds.width
        guard width > 0, width != measuredWidth, !applyingLayout else { return }
        applyingLayout = true
        measuredWidth = width
        measureContent(width: width)
        scroll.layoutIfNeeded()
        lastOffset = scroll.contentOffset.y
        applyingLayout = false
        schedulePositionUpdate()
    }

    func apply(_ configuration: ChatScrollView<Content>) {
        onOlder = configuration.onOlder
        onNewer = configuration.onNewer
        onAtBottom = configuration.onAtBottom
        hasOlder = configuration.hasOlder
        hasNewer = configuration.hasNewer

        let changed = revision != configuration.revision
        let prepended = firstMessageID != nil && firstMessageID != configuration.firstMessageID
        let shouldJump = jumpRequest != configuration.jumpRequest
        revision = configuration.revision
        firstMessageID = configuration.firstMessageID
        jumpRequest = configuration.jumpRequest
        if changed || shouldJump {
            pendingPage = false
            pendingOlder = false
        }

        if changed {
            let oldHeight = scroll.contentSize.height
            let oldOffset = scroll.contentOffset.y
            applyingLayout = true
            hosting.rootView = configuration.content()
            if isViewLoaded, scroll.bounds.width > 0 {
                measureContent(width: scroll.bounds.width)
                scroll.layoutIfNeeded()
                if prepended {
                    let delta = scroll.contentSize.height - oldHeight
                    scroll.contentOffset.y = max(0, oldOffset + delta)
                }
                lastOffset = scroll.contentOffset.y
            }
            applyingLayout = false
        }

        if shouldJump, isViewLoaded, scroll.bounds.height > 0 {
            scroll.setContentOffset(CGPoint(x: 0, y: bottomOffset), animated: true)
        }
        schedulePositionUpdate()
    }

    private func measureContent(width: CGFloat) {
        let size = hosting.sizeThatFits(in: CGSize(width: width, height: 1_000_000))
        heightConstraint?.constant = max(1, ceil(size.height))
        hosting.view.setNeedsLayout()
        view.setNeedsLayout()
        view.layoutIfNeeded()
    }

    private var bottomOffset: CGFloat {
        max(0, scroll.contentSize.height - scroll.bounds.height)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let offset = scrollView.contentOffset.y
        let movement = offset - lastOffset
        lastOffset = offset
        guard !applyingLayout else { return }
        schedulePositionUpdate()

        if pendingOlder && offset > 280 {
            pendingOlder = false
            pendingPage = false
        }

        // Only user-driven scrolling can request a page. Layout changes and
        // animated jumps must never trigger another fetch.
        guard !pendingPage,
              scrollView.isDragging || scrollView.isDecelerating || scrollView.isTracking else { return }
        let threshold: CGFloat = 140
        if movement < 0, offset <= threshold, hasOlder {
            // UIKit can overwrite a content-offset adjustment during a drag
            // or deceleration. Prepend once that motion has settled.
            pendingPage = true
            pendingOlder = true
        } else if movement > 0, bottomOffset - offset <= threshold, hasNewer {
            pendingPage = true
            DispatchQueue.main.async { [weak self] in self?.onNewer?() }
        }
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { finishPendingOlder() }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        finishPendingOlder()
    }

    private func finishPendingOlder() {
        guard pendingOlder else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.pendingOlder,
                  !self.scroll.isDragging, !self.scroll.isDecelerating else { return }
            self.pendingOlder = false
            self.onOlder?()
        }
    }

    private func schedulePositionUpdate() {
        guard !positionUpdateScheduled else { return }
        positionUpdateScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.positionUpdateScheduled = false
            guard self.isViewLoaded, self.scroll.bounds.height > 0 else { return }
            self.onAtBottom?(self.bottomOffset - self.scroll.contentOffset.y <= 36)
        }
    }
}
