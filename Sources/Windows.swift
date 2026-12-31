import AppKit

/// A see-through window that floats above other apps and never takes over from them.
class FloatingWindow: NSPanel {
    static func make(size: NSSize) -> Self {
        let w = Self(contentRect: NSRect(origin: .zero, size: size),
                     styleMask: [.borderless, .nonactivatingPanel],
                     backing: .buffered, defer: false)
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = false
        w.hidesOnDeactivate = false
        w.isReleasedWhenClosed = false
        w.level = .statusBar
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        return w
    }

    required override init(contentRect: NSRect, styleMask: NSWindow.StyleMask,
                           backing: NSWindow.BackingStoreType, defer flag: Bool) {
        super.init(contentRect: contentRect, styleMask: styleMask, backing: backing, defer: flag)
    }
}

/// A floating window you can drag by any part of it. Plain clicks still reach its buttons.
final class DraggablePanel: FloatingWindow {
    let drag = DragTracker()
    /// True when this mouse gesture belongs to the text field, so selecting text doesn't drag the panel.
    var ownsPointer: (NSEvent) -> Bool = { _ in false }
    /// Escape while the panel is the key window.
    var onEscape: () -> Void = {}
    private var fieldHoldsPointer = false

    override func cancelOperation(_ sender: Any?) { onEscape() }

    /// The panel can take the keyboard for the text field without becoming the main window.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            fieldHoldsPointer = ownsPointer(event)
            if fieldHoldsPointer {
                makeKey()
                super.sendEvent(event)
            } else {
                drag.begin()
                super.sendEvent(event)
            }
        case .leftMouseDragged:
            if fieldHoldsPointer { super.sendEvent(event) } else { drag.move() }
        case .leftMouseUp:
            if fieldHoldsPointer {
                fieldHoldsPointer = false
                super.sendEvent(event)
            } else if drag.endedAsClick() {
                super.sendEvent(event)
            } else if let away = NSEvent.mouseEvent(with: .leftMouseUp, location: NSPoint(x: -500, y: -500),
                                                    modifierFlags: [], timestamp: event.timestamp,
                                                    windowNumber: windowNumber, context: nil,
                                                    eventNumber: event.eventNumber, clickCount: 1, pressure: 0) {
                // It was a drag. Release the mouse outside the page so no button gets pressed.
                super.sendEvent(away)
            }
        default:
            super.sendEvent(event)
        }
    }
}

/// Tells a click from a drag: it is a drag once the pointer has moved a few points.
final class DragTracker {
    var onBegin: () -> Void = {}
    var onMove: (NSPoint) -> Void = { _ in }
    /// Called when a drag finishes, so the orb's place can be remembered.
    var onEnd: () -> Void = {}

    private var start: NSPoint?
    private var isDragging = false

    func begin() { start = Pointer.location(); isDragging = false }

    func move() {
        guard let start else { return }
        let now = Pointer.location()
        let by = NSPoint(x: now.x - start.x, y: now.y - start.y)
        if !isDragging {
            guard hypot(by.x, by.y) > 4 else { return }
            isDragging = true
            onBegin()
        }
        onMove(by)
    }

    /// Returns true for a real click: pressed and released here, without dragging.
    func endedAsClick() -> Bool {
        let dragged = start != nil && isDragging
        defer { start = nil; isDragging = false }
        if dragged { onEnd() }
        return start != nil && !isDragging
    }
}

enum Pointer {
    /// Where the mouse pointer is. A variable, so that tests can steer it.
    static var location: () -> NSPoint = { NSEvent.mouseLocation }
}

enum Screens {
    /// The screen that holds the middle of this rectangle, or else the main one.
    static func containing(_ r: NSRect) -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSPoint(x: r.midX, y: r.midY)) } ?? NSScreen.screens.first
    }

    /// Moves a rectangle just enough to fit on the screen nearest to `place`.
    static func keepInside(_ r: NSRect, near place: NSRect) -> NSRect {
        guard let area = containing(place)?.visibleFrame.insetBy(dx: 8, dy: 8) else { return r }
        return NSRect(x: max(area.minX, min(r.minX, area.maxX - r.width)),
                      y: max(area.minY, min(r.minY, area.maxY - r.height)),
                      width: r.width, height: r.height)
    }
}
