import AppKit
import SwiftUI

/// Applied inside a ScrollView: keep its native, draggable scroller slim without changing the system preference.
struct OverlayScrollStyle: NSViewRepresentable {
    func makeNSView(context: Context) -> ScrollStyleView { ScrollStyleView() }
    func updateNSView(_ view: ScrollStyleView, context: Context) { view.scheduleStyle() }
    static func dismantleNSView(_ view: ScrollStyleView, coordinator: ()) { view.stopObserving() }

    final class ScrollStyleView: NSView {
        private weak var styledScroll: NSScrollView?
        private var styleObservation: NSKeyValueObservation?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            scheduleStyle()
        }

        override func viewDidMoveToSuperview() {
            super.viewDidMoveToSuperview()
            scheduleStyle()
        }

        override func layout() {
            super.layout()
            scheduleStyle()
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func stopObserving() {
            styleObservation?.invalidate()
            styleObservation = nil
            styledScroll = nil
        }

        func scheduleStyle() {
            // SwiftUI applies the system style during its own layout pass; configure once that pass finishes.
            DispatchQueue.main.async { [weak self] in self?.applyStyle() }
        }

        func applyStyle() {
            guard let scroll = enclosingScrollView else { return }
            if styledScroll !== scroll {
                styledScroll = scroll
                styleObservation = scroll.observe(\.scrollerStyle, options: [.new]) { [weak self] _, change in
                    guard change.newValue != .overlay else { return }
                    Task { @MainActor [weak self] in self?.applyStyle() }
                }
            }
            if scroll.scrollerStyle != .overlay { scroll.scrollerStyle = .overlay }
            if !scroll.autohidesScrollers { scroll.autohidesScrollers = true }
            if scroll.verticalScroller?.controlSize != .small { scroll.verticalScroller?.controlSize = .small }
        }
    }
}
