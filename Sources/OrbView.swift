import AppKit

/// The glowing ball. It draws itself and reports clicks and drags.
final class OrbView: NSView {
    /// How wide the ball is, and how much room its glow gets on every side.
    static let ball: CGFloat = 64
    static let glow: CGFloat = 26
    static var windowSize: CGFloat { ball + glow * 2 }

    var onClick: () -> Void = {}
    let drag = DragTracker()

    /// The glow is evergreen at rest, and lamplight amber while someone is working on an answer.
    var isWorking = false { didSet { if isWorking != oldValue { colorHalo() } } }

    private let halo = CAGradientLayer()
    private let body = CALayer()
    private let shade = CAGradientLayer()
    private let shine = CAGradientLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true

        // Soft light around the ball.
        halo.type = .radial
        halo.frame = bounds
        halo.startPoint = CGPoint(x: 0.5, y: 0.5)
        halo.endPoint = CGPoint(x: 1, y: 1)
        halo.locations = [0, 0.5, 0.75, 1]
        colorHalo()

        // The ball: Pip's portrait from Outrein's app icon, on deep green.
        body.frame = bounds.insetBy(dx: Self.glow, dy: Self.glow)
        body.cornerRadius = Self.ball / 2
        body.masksToBounds = true
        body.backgroundColor = NSColor(srgbRed: 0, green: 0.16, blue: 0.09, alpha: 1).cgColor
        body.contents = Art.image("orb.png")
        body.contentsGravity = .resizeAspectFill
        body.minificationFilter = .trilinear
        body.borderWidth = 1
        body.borderColor = NSColor(srgbRed: 0.65, green: 0.85, blue: 0.77, alpha: 0.55).cgColor

        // Darker toward the edge, so the portrait looks round like a glass ball.
        shade.type = .radial
        shade.frame = body.bounds
        shade.startPoint = CGPoint(x: 0.45, y: 0.6)
        shade.endPoint = CGPoint(x: 1.02, y: -0.02)
        shade.colors = [NSColor.clear.cgColor, NSColor.clear.cgColor,
                        NSColor(srgbRed: 0, green: 0.09, blue: 0.05, alpha: 0.7).cgColor]
        shade.locations = [0, 0.6, 1]

        // A small reflection, like light on glass.
        shine.frame = CGRect(x: Self.ball * 0.14, y: Self.ball * 0.70,
                             width: Self.ball * 0.34, height: Self.ball * 0.17)
        shine.cornerRadius = shine.frame.height / 2
        shine.colors = [NSColor.white.withAlphaComponent(0.02).cgColor,
                        NSColor.white.withAlphaComponent(0.42).cgColor]
        shine.transform = CATransform3DMakeRotation(0.6, 0, 0, 1)

        layer?.addSublayer(halo)
        layer?.addSublayer(body)
        body.addSublayer(shade)
        body.addSublayer(shine)
        breathe()

        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("Orb")
        setAccessibilityHelp("Shows or hides the birds")
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private func colorHalo() {
        let light = isWorking ? NSColor(srgbRed: 0.95, green: 0.70, blue: 0.24, alpha: 1)
                              : NSColor(srgbRed: 0.36, green: 0.77, blue: 0.65, alpha: 1)
        halo.colors = [0.9, 0.6, 0.15, 0].map { light.withAlphaComponent($0).cgColor }
    }

    /// Slow glow in and out, unless the Mac is set to reduce motion.
    private func breathe() {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 0.6
        pulse.toValue = 1
        pulse.duration = 2.2
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        halo.add(pulse, forKey: "breathe")
    }

    // The orb reacts to the first click, even while another app is in front.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { drag.begin() }
    override func mouseDragged(with event: NSEvent) { drag.move() }
    override func mouseUp(with event: NSEvent) { if drag.endedAsClick() { onClick() } }
    override func accessibilityPerformPress() -> Bool { onClick(); return true }
}

/// Pictures from the "art" folder beside Orbs.app, or the spare copies inside the app.
enum Art {
    static func url(_ name: String) -> URL? {
        let beside = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("art/\(name)")
        if FileManager.default.fileExists(atPath: beside.path) { return beside }
        return Bundle.main.resourceURL?.appendingPathComponent("art/\(name)")
    }
    static func image(_ name: String) -> NSImage? { url(name).flatMap { NSImage(contentsOf: $0) } }
}
