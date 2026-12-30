import AppKit

/// Owns the orb's window and decides where it sits.
final class OrbController {
    /// The gap between the ball and the edges of the screen.
    static let cornerGap: CGFloat = 24

    let window: NSPanel
    let view: OrbView

    init() {
        let size = OrbView.windowSize
        view = OrbView(frame: NSRect(x: 0, y: 0, width: size, height: size))
        window = FloatingWindow.make(size: view.frame.size)
        window.contentView = view
        moveToCorner()
        window.orderFrontRegardless()
    }

    /// True until you move the orb somewhere else.
    private(set) var isInCorner = true

    /// Puts the ball in the bottom right corner, clear of the Dock.
    func moveToCorner() {
        isInCorner = true
        guard let area = NSScreen.screens.first?.visibleFrame else { return }
        ballFrame = NSRect(x: area.maxX - Self.cornerGap - OrbView.ball,
                           y: area.minY + Self.cornerGap,
                           width: OrbView.ball, height: OrbView.ball)
    }

    func move(to frame: NSRect) {
        isInCorner = false
        ballFrame = frame
    }

    /// The visible ball on screen. The window is larger, to leave room for the glow.
    private(set) var ballFrame: NSRect {
        get { window.frame.insetBy(dx: OrbView.glow, dy: OrbView.glow) }
        set { window.setFrameOrigin(NSPoint(x: newValue.minX - OrbView.glow,
                                            y: newValue.minY - OrbView.glow)) }
    }
}
