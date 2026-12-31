import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var orb: OrbController!
    var panel: PanelController!
    var menuBar: MenuBar!
    let carry = CarryMode()
    let conversation = Conversation()
    let shortcut = Shortcut()
    let recorder = ShortcutRecorder()
    lazy var setup = SetupWindow(conversation.outrein)

    func applicationDidFinishLaunching(_ notification: Notification) {
        orb = OrbController()
        panel = PanelController()
        panel.onResize = { [weak self] in self?.placePanel() }
        orb.view.onClick = { [weak self] in self?.togglePanel() }
        panel.onTalk = { [weak self] in self?.conversation.buttonPressed(by: $0) }
        panel.onPick = { [weak self] in self?.conversation.pick($0) }
        panel.onAsk = { [weak self] in self?.conversation.typed($0) }
        panel.onTyping = { [weak self] in self?.conversation.typingStarted() }
        panel.onEscape = { [weak self] in
            guard let self, self.panel.isShown else { return }
            self.hidePanel()
        }
        panel.onBirds = { [weak self] in self?.conversation.birds = $0 }
        conversation.onChange = { [weak self] in
            self?.panel.show($0)
            self?.orb.view.isWorking = $0.mode == .thinking || $0.mode == .answering
        }
        conversation.onSetupNeeded = { [weak self] in self?.setup.show() }
        setUpDragging()
        setUpMenuBar()
        setUpShortcut()
        setup.showIfNeeded()
    }

    /// If a display is added or removed, or the Dock changes, stay on screen.
    func applicationDidChangeScreenParameters(_ notification: Notification) {
        orb.rehome()
        placePanel()
    }

    func setUpMenuBar() {
        menuBar = MenuBar()
        menuBar.facesAreShown = { [weak self] in self?.panel.isShown ?? false }
        menuBar.orbIsShown = { [weak self] in self?.orb.window.isVisible ?? false }
        menuBar.toggleFaces = { [weak self] in
            self?.showOrb()          // the faces sit next to the orb, so bring it back if hidden
            self?.togglePanel()
        }
        menuBar.toggleOrb = { [weak self] in
            guard let self else { return }
            if self.orb.window.isVisible { self.hideOrb() } else { self.showOrb() }
        }
        menuBar.isMuted = { [weak self] in self?.conversation.speaker.isMuted ?? false }
        menuBar.toggleVoices = { [weak self] in self?.conversation.speaker.isMuted.toggle() }
        menuBar.isHandsFree = { [weak self] in self?.conversation.isHandsFree ?? false }
        menuBar.toggleHandsFree = { [weak self] in self?.conversation.isHandsFree.toggle() }
        menuBar.isSaving = { [weak self] in self?.conversation.assistant.isSaving ?? true }
        menuBar.isAlone = { [weak self] in self?.conversation.outrein.isOwnEngine ?? false }
        menuBar.toggleSaving = { [weak self] in self?.conversation.assistant.isSaving.toggle() }
        menuBar.shortcutReady = { [weak self] in self?.shortcut.isRegistered ?? false }
        menuBar.shortcutChoice = { [weak self] in self?.shortcut.choice ?? .default }
        menuBar.shortcutProblem = { [weak self] in
            guard let self else { return nil }
            if let note = self.shortcut.lastChangeNote { return note }
            return ShortcutLogic.menuNote(choice: self.shortcut.choice,
                                          registered: self.shortcut.isRegistered,
                                          takenByAnotherApp: self.shortcut.takenByAnotherApp)
        }
        menuBar.changeShortcut = { [weak self] in self?.recorder.show() }
        menuBar.setUp = { [weak self] in self?.setup.show() }
        menuBar.editLook = {
            do {
                // TextEdit shows the page as code only when it is told to, so point to the file instead.
                if let page = try Look.toEdit() { NSWorkspace.shared.activateFileViewerSelecting([page]) }
            } catch { NSAlert(error: error).runModal() }
        }
        menuBar.moveOrb = { [weak self] in self?.showOrb(); self?.carry.start() }
        menuBar.backToCorner = { [weak self] in
            self?.carry.stop()
            self?.showOrb()
            self?.orb.moveToCorner()
            self?.placePanel()
        }
        carry.onMove = { [weak self] point in
            let half = OrbView.ball / 2
            let ball = NSRect(x: point.x - half, y: point.y - half, width: half * 2, height: half * 2)
            self?.moveOrb(to: ball, near: ball)
            self?.placePanel()
        }
        carry.onStop = { [weak self] in self?.orb.savePlace() }
    }

    /// Control-Shift-Space shows the panel from any app, and hides it again.
    func setUpShortcut() {
        shortcut.onPress = { [weak self] in self?.toggleFromShortcut() }
        shortcut.start()
        recorder.current = { [weak self] in self?.shortcut.choice ?? .default }
        recorder.onChange = { [weak self] proposed in
            guard let self else { return .keptPrevious(.default, note: "") }
            let change = self.shortcut.apply(proposed)
            self.panel.setShortcutHint(self.shortcut.choice)
            return change
        }
        panel.setShortcutHint(shortcut.choice)
    }

    func toggleFromShortcut() {
        switch ShortcutLogic.press(panelShown: panel.isShown) {
        case .hidePanel:
            hidePanel()
        case .summon:
            showOrb()
            placePanel()
            panel.show()
            panel.focusAsk()
        }
    }

    func showOrb() { orb.window.orderFrontRegardless() }

    func hideOrb() {
        carry.stop()
        if panel.isShown { hidePanel() }
        orb.window.orderOut(nil)
    }

    /// Dragging either one moves both, so the panel always stays next to the orb.
    func setUpDragging() {
        var ballStart = NSRect.zero, panelStart = NSRect.zero

        let begin = { [weak self] in
            guard let self else { return }
            ballStart = self.orb.ballFrame
            panelStart = self.panel.window.frame
        }
        orb.view.drag.onBegin = begin
        panel.window.drag.onBegin = begin
        let remember = { [weak self] in self?.orb.savePlace() ?? () }
        orb.view.drag.onEnd = remember
        panel.window.drag.onEnd = remember

        orb.view.drag.onMove = { [weak self] by in
            guard let self else { return }
            self.moveOrb(to: ballStart.offsetBy(dx: by.x, dy: by.y), near: NSRect(origin: Pointer.location(), size: .zero))
            self.placePanel()
        }
        panel.window.drag.onMove = { [weak self] by in
            guard let self else { return }
            // Treat the pair as one shape, so neither can end up off the screen.
            let pair = ballStart.union(panelStart)
            let wanted = pair.offsetBy(dx: by.x, dy: by.y)
            let landed = Screens.keepInside(wanted, near: NSRect(origin: Pointer.location(), size: .zero))
            let dx = landed.minX - pair.minX, dy = landed.minY - pair.minY
            self.orb.move(to: ballStart.offsetBy(dx: dx, dy: dy))
            self.panel.window.setFrameOrigin(NSPoint(x: panelStart.minX + dx, y: panelStart.minY + dy))
        }
    }

    func moveOrb(to ball: NSRect, near place: NSRect) {
        orb.move(to: Screens.keepInside(ball, near: place))
    }

    /// A download that is under way is put aside first, so it can go on next time.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard setup.setup.isFetching else { return .terminateNow }
        setup.setup.pause { sender.reply(toApplicationShouldTerminate: true) }
        // Quitting matters more than the download, so don't wait long.
        let limit = Timer(timeInterval: 3, repeats: false) { _ in MainActor.assumeIsolated { sender.reply(toApplicationShouldTerminate: true) } }
        RunLoop.main.add(limit, forMode: .common)
        RunLoop.main.add(limit, forMode: .modalPanel)
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        orb.savePlace()
        shortcut.stop()
        conversation.speaker.stop()
        conversation.outrein.close()
    }

    func togglePanel() {
        if panel.isShown { hidePanel() } else { placePanel(); panel.show() }
    }

    /// Hiding the panel always switches the microphone off too.
    func hidePanel() {
        conversation.panelHidden()
        panel.hide()
    }

    /// Puts the panel beside the orb: on the left if there is room, otherwise on the right.
    func placePanel() {
        let ball = orb.ballFrame, size = panel.window.frame.size, gap: CGFloat = 18
        guard let area = Screens.containing(ball).map(\.visibleFrame) else { return }
        var x = ball.minX - gap - size.width
        if x < area.minX { x = ball.maxX + gap }
        let y = min(max(ball.minY, area.minY + 8), area.maxY - 8 - size.height)
        panel.window.setFrameOrigin(NSPoint(x: x, y: y))
    }
}

// Before 0.1.0, Orbs had another id, and then another folder. Keep what is there.
if let old = UserDefaults(suiteName: "local.orbs.app") {
    for key in ["muted", "saveChats", "handsFree"] where UserDefaults.standard.object(forKey: key) == nil {
        if let value = old.object(forKey: key) { UserDefaults.standard.set(value, forKey: key) }
    }
}

let oldFolder = URL.applicationSupportDirectory.appendingPathComponent("Orbs")
if FileManager.default.fileExists(atPath: oldFolder.path), !FileManager.default.fileExists(atPath: Look.yours.path) {
    try? FileManager.default.moveItem(at: oldFolder, to: Look.yours)
}

signal(SIGPIPE, SIG_IGN)   // if Outrein quits mid-question, Orbs carries on
let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
