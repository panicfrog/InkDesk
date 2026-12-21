import InkDeskCore
import SwiftUI

struct ChapterTextView: NSViewRepresentable {
    let value, query: String
    let size, fraction: Double
    let changed: (Double) -> Void
    @MainActor final class Observer: NSObject {
        var observer: NSObjectProtocol?
        var initialized = false
        var font: Double = 0
        var last = -1.0
        var action: ((Double) -> Void)?
        func fraction(_ s: NSScrollView) -> Double {
            let distance = max(1, (s.documentView?.frame.height ?? 0) - s.contentView.bounds.height)
            return max(0, min(1, s.contentView.bounds.minY / distance))
        }
        func track(_ s: NSScrollView) {
            guard initialized else { return }
            let value = fraction(s)
            if abs(last - value) > 0.00001 {
                last = value
                action?(value)
            }
        }

    }
    func makeCoordinator() -> Observer { Observer() }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        let view = scroll.documentView as! NSTextView
        view.isEditable = false
        view.isRichText = false
        view.textContainerInset = NSSize(width: 20, height: 12)
        view.textColor = .textColor
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 7
        style.paragraphSpacing = 10
        view.defaultParagraphStyle = style
        view.string = value
        scroll.contentView.postsBoundsChangedNotifications = true
        let o = context.coordinator
        o.action = changed
        o.observer = NotificationCenter.default.addObserver(
            forName: NSView.boundsDidChangeNotification, object: scroll.contentView, queue: .main
        ) { [weak o, weak scroll] _ in
            MainActor.assumeIsolated { if let s = scroll { o?.track(s) } }
        }
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let o = context.coordinator
        guard o.font != size, let v = scroll.documentView as? NSTextView else { return }
        let first = o.font == 0
        let target = first ? fraction : o.fraction(scroll)
        o.font = size
        o.initialized = false
        v.font = NSFont(name: "Songti SC", size: size) ?? .systemFont(ofSize: size)
        DispatchQueue.main.async {
            guard o.font == size else { return }
            scroll.layoutSubtreeIfNeeded()
            if let t = v.textContainer { v.layoutManager?.ensureLayout(for: t) }
            let found = (value as NSString).range(of: query, options: .caseInsensitive)
            if first && !query.isEmpty && found.location != NSNotFound {
                v.setSelectedRange(found)
                v.scrollRangeToVisible(found)
                v.showFindIndicator(for: found)
            } else {
                scroll.contentView.scroll(
                    to: NSPoint(x: 0, y: target * max(0, v.frame.height - scroll.contentView.bounds.height)))
                scroll.reflectScrolledClipView(scroll.contentView)
            }
            o.initialized = true
            o.track(scroll)
        }
    }
    static func dismantleNSView(_ nsView: NSScrollView, coordinator: Observer) {
        if let token = coordinator.observer { NotificationCenter.default.removeObserver(token) }
        coordinator.initialized = false
        coordinator.action = nil
    }
}
