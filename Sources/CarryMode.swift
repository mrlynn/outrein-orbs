import AppKit

/// "Move Orb" from the menu: the orb follows the pointer until the next click.
final class CarryMode {
    var onMove: (NSPoint) -> Void = { _ in }
    /// Called when the orb is dropped, so its place can be remembered.
    var onStop: () -> Void = {}
    private var timer: Timer?
    private var watchers: [Any] = []

    var isActive: Bool { timer != nil }

    func start() {
        stop()
        let t = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.onMove(Pointer.location()) }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        // A click on the orb or panel drops it, and does nothing else.
        if let w = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown, handler: { [weak self] _ in self?.stop(); return nil }) {
            watchers.append(w)
        }
        // At a screen edge the pointer can be outside the orb. A click there drops it too.
        if let w = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown, handler: { [weak self] _ in self?.stop() }) {
            watchers.append(w)
        }
    }

    func stop() {
        let wasActive = timer != nil
        timer?.invalidate()
        timer = nil
        watchers.forEach(NSEvent.removeMonitor)
        watchers = []
        if wasActive { onStop() }
    }
}
