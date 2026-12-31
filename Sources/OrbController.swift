import AppKit

/// Owns the orb's window and decides where it sits.
final class OrbController {
    /// The gap between the ball and the edges of the screen.
    static let cornerGap: CGFloat = OrbPlace.cornerGap

    let window: NSPanel
    let view: OrbView

    init() {
        let size = OrbView.windowSize
        view = OrbView(frame: NSRect(x: 0, y: 0, width: size, height: size))
        window = FloatingWindow.make(size: view.frame.size)
        window.contentView = view
        restorePlace()
        window.orderFrontRegardless()
    }

    /// True until you move the orb somewhere else.
    private(set) var isInCorner = true
    /// Last saved place, so a display change can put the ball back on the same screen.
    private var saved: OrbPlace.Saved?

    /// Puts the ball in the bottom right corner, clear of the Dock.
    func moveToCorner() {
        isInCorner = true
        guard let area = NSScreen.screens.first?.visibleFrame else { return }
        ballFrame = NSRect(x: area.maxX - Self.cornerGap - OrbView.ball,
                           y: area.minY + Self.cornerGap,
                           width: OrbView.ball, height: OrbView.ball)
        savePlace()
    }

    func move(to frame: NSRect) {
        isInCorner = false
        ballFrame = frame
    }

    /// Remember the screen and the offset from a corner, so the next launch can restore it.
    func savePlace() {
        saved = OrbPlace.save(ball: ballFrame, screens: Self.screens(), isCorner: isInCorner)
        guard let saved else { return }
        let defaults = UserDefaults.standard
        defaults.set(saved.screenID, forKey: "orbScreen")
        defaults.set(saved.corner.rawValue, forKey: "orbCorner")
        defaults.set(Double(saved.dx), forKey: "orbDX")
        defaults.set(Double(saved.dy), forKey: "orbDY")
        defaults.set(saved.isCorner, forKey: "orbInCorner")
    }

    /// Put the ball back where it was left. A missing screen falls back to the corner.
    func restorePlace() {
        saved = Self.loadSaved()
        applySavedPlace()
    }

    /// After a display is added or removed, restore the saved place and stay on screen.
    func rehome() {
        if saved == nil { saved = Self.loadSaved() }
        applySavedPlace()
    }

    private func applySavedPlace() {
        let screens = Self.screens()
        guard let restored = OrbPlace.restore(saved: saved, screens: screens, ball: OrbView.ball) else {
            moveToCorner()
            return
        }
        isInCorner = restored.isCorner
        ballFrame = restored.frame
        if saved?.screenID != OrbPlace.containing(ballFrame, in: screens)?.id {
            savePlace()
        }
    }

    /// The visible ball on screen. The window is larger, to leave room for the glow.
    private(set) var ballFrame: NSRect {
        get { window.frame.insetBy(dx: OrbView.glow, dy: OrbView.glow) }
        set { window.setFrameOrigin(NSPoint(x: newValue.minX - OrbView.glow,
                                            y: newValue.minY - OrbView.glow)) }
    }

    private static func screens() -> [OrbPlace.Screen] {
        NSScreen.screens.map { screen in
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            return OrbPlace.Screen(id: number?.stringValue ?? screen.localizedName, visible: screen.visibleFrame)
        }
    }

    private static func loadSaved() -> OrbPlace.Saved? {
        let defaults = UserDefaults.standard
        guard let screenID = defaults.string(forKey: "orbScreen"),
              let cornerName = defaults.string(forKey: "orbCorner"),
              let corner = OrbPlace.Corner(rawValue: cornerName) else { return nil }
        return OrbPlace.Saved(screenID: screenID, corner: corner,
                              dx: CGFloat(defaults.double(forKey: "orbDX")),
                              dy: CGFloat(defaults.double(forKey: "orbDY")),
                              isCorner: defaults.bool(forKey: "orbInCorner"))
    }
}
