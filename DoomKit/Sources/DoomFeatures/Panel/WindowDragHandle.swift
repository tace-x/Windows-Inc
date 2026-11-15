#if canImport(AppKit) && canImport(SwiftUI)
import AppKit
import SwiftUI

/// An NSViewRepresentable component that enables native window dragging
/// from a designated header/toolbar area, preventing entire background dragging.
public struct WindowDragHandle: NSViewRepresentable {
    public init() {}

    public func makeNSView(context: Context) -> DragNSView {
        DragNSView()
    }

    public func updateNSView(_ nsView: DragNSView, context: Context) {}

    public final class DragNSView: NSView {
        public override var mouseDownCanMoveWindow: Bool {
            true
        }

        public override func mouseDown(with event: NSEvent) {
            if let window = self.window {
                if let panel = window as? DoomPanel {
                    panel.wasMovedByUser = true
                }
                window.performDrag(with: event)
            } else {
                super.mouseDown(with: event)
            }
        }

        public override func mouseDragged(with event: NSEvent) {
            super.mouseDragged(with: event)
            if let panel = self.window as? DoomPanel {
                panel.wasMovedByUser = true
            }
        }
    }
}
#endif
