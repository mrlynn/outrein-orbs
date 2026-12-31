import AppKit

/// A small window for changing or turning off the global shortcut.
final class ShortcutRecorder: NSObject, NSWindowDelegate {
    var onChange: (ShortcutChoice) -> ShortcutLogic.Change = { _ in .keptPrevious(.default, note: "") }
    var current: () -> ShortcutChoice = { .default }

    private var window: NSPanel?
    private var field: RecorderField?
    private var note: NSTextField?
    private var monitor: Any?

    func show() {
        if window == nil { build() }
        refresh()
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        if !recording { window?.makeFirstResponder(nil) }
    }

    func windowWillClose(_ notification: Notification) {
        stopWatching()
    }

    private func build() {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 196),
                            styleMask: [.titled, .closable],
                            backing: .buffered, defer: false)
        panel.title = "Keyboard Shortcut"
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.level = .floating

        let glass = NSGlassEffectView(frame: panel.contentView!.bounds)
        glass.autoresizingMask = [.width, .height]
        glass.style = .regular

        let title = label("Summon Orbs", size: 15, weight: .semibold)
        title.frame = NSRect(x: 20, y: 148, width: 320, height: 20)
        let help = label("Click the field, then press a new shortcut.", size: 12, weight: .regular)
        help.textColor = .secondaryLabelColor
        help.frame = NSRect(x: 20, y: 128, width: 320, height: 18)

        let recorder = RecorderField(frame: NSRect(x: 20, y: 90, width: 320, height: 28))
        recorder.onBegin = { [weak self] in self?.startWatching() }
        recorder.onKey = { [weak self] event in self?.record(event) }
        field = recorder

        let status = label("", size: 12, weight: .regular)
        status.textColor = .secondaryLabelColor
        status.frame = NSRect(x: 20, y: 64, width: 320, height: 18)
        note = status

        let off = NSButton(title: "Turn Off", target: self, action: #selector(turnOff))
        off.bezelStyle = .rounded
        off.frame = NSRect(x: 20, y: 20, width: 90, height: 28)
        off.setAccessibilityLabel("Turn off the shortcut")

        let reset = NSButton(title: "Use Default", target: self, action: #selector(useDefault))
        reset.bezelStyle = .rounded
        reset.frame = NSRect(x: 118, y: 20, width: 110, height: 28)
        reset.setAccessibilityLabel("Use the default shortcut")

        let done = NSButton(title: "Done", target: self, action: #selector(close))
        done.bezelStyle = .rounded
        done.keyEquivalent = "\r"
        done.frame = NSRect(x: 250, y: 20, width: 90, height: 28)
        done.setAccessibilityLabel("Done")

        let box = NSView(frame: glass.bounds)
        box.autoresizingMask = [.width, .height]
        [title, help, recorder, status, off, reset, done].forEach(box.addSubview)
        glass.contentView = box
        panel.contentView = glass
        panel.center()
        window = panel
    }

    private func refresh(message: String? = nil) {
        let choice = current()
        field?.show(choice)
        if window?.firstResponder === field { window?.makeFirstResponder(nil) }
        note?.stringValue = message ?? (choice.enabled ? "This shortcut works from any app." : "The shortcut is off.")
    }

    private var recording = false

    private func startWatching() {
        stopWatching()
        recording = true
        field?.showRecording()
        window?.makeFirstResponder(field)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.record(event)
            return nil
        }
    }

    private func stopWatching() {
        recording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private func record(_ event: NSEvent) {
        guard recording || event.keyCode == 53 else { return }
        if event.keyCode == 53 { // Escape
            stopWatching()
            refresh()
            return
        }
        let proposed = ShortcutChoice(enabled: true,
                                      keyCode: UInt32(event.keyCode),
                                      carbonModifiers: ShortcutChoice.carbonModifiers(from: event.modifierFlags))
        stopWatching()
        apply(proposed)
    }

    private func apply(_ proposed: ShortcutChoice) {
        switch onChange(proposed) {
        case .applied(let saved):
            refresh(message: "Saved \(saved.displayName).")
        case .turnedOff:
            refresh(message: "The shortcut is off.")
        case .keptPrevious(_, let note):
            refresh(message: note)
        }
    }

    @objc private func turnOff() {
        stopWatching()
        apply(ShortcutChoice(enabled: false, keyCode: current().keyCode, carbonModifiers: current().carbonModifiers))
    }

    @objc private func useDefault() {
        stopWatching()
        apply(.default)
    }

    @objc private func close() {
        stopWatching()
        window?.close()
    }

    private func label(_ text: String, size: CGFloat, weight: NSFont.Weight) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: size, weight: weight)
        field.isBezeled = false
        field.drawsBackground = false
        return field
    }
}

/// The field that shows the current shortcut and starts recording on click.
private final class RecorderField: NSTextField {
    var onBegin: () -> Void = {}
    var onKey: (NSEvent) -> Void = { _ in }
    private var showsFocusRing = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isEditable = false
        isSelectable = false
        isBezeled = true
        bezelStyle = .roundedBezel
        drawsBackground = true
        backgroundColor = .controlBackgroundColor
        textColor = .labelColor
        alignment = .center
        font = .systemFont(ofSize: 13, weight: .regular)
        focusRingType = .default
        setAccessibilityLabel("Keyboard shortcut")
        setAccessibilityHelp("Click, then press a new shortcut")
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        onBegin()
    }

    override func keyDown(with event: NSEvent) {
        onKey(event)
    }

    override func becomeFirstResponder() -> Bool {
        needsDisplay = true
        return super.becomeFirstResponder()
    }

    override func resignFirstResponder() -> Bool {
        needsDisplay = true
        return super.resignFirstResponder()
    }

    override var focusRingMaskBounds: NSRect { bounds }

    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 6, yRadius: 6).fill()
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard showsFocusRing else { return }
        NSGraphicsContext.saveGraphicsState()
        NSColor.keyboardFocusIndicatorColor.setStroke()
        let ring = NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5), xRadius: 6, yRadius: 6)
        ring.lineWidth = 3
        ring.stroke()
        NSGraphicsContext.restoreGraphicsState()
    }

    func show(_ choice: ShortcutChoice) {
        showsFocusRing = false
        isEditable = false
        placeholderString = nil
        textColor = .labelColor
        backgroundColor = .controlBackgroundColor
        stringValue = choice.enabled ? choice.displayName : "Off"
        setAccessibilityValue(choice.spokenName)
        needsDisplay = true
    }

    func showRecording() {
        showsFocusRing = true
        isEditable = true
        stringValue = ""
        placeholderString = "Press a shortcut…"
        textColor = .labelColor
        backgroundColor = .controlBackgroundColor
        setAccessibilityValue("Press a shortcut")
        needsDisplay = true
    }
}
