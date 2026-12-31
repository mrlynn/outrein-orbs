import AppKit
import WebKit

/// The glass panel. Everything you see on it comes from panel.html.
/// This file only supplies the window, the glass, and the link to that page.
final class PanelController: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    let window: DraggablePanel
    /// Called when the page changes size, so the panel can be placed again.
    var onResize: () -> Void = {}
    /// Called when the Talk button is pressed.
    var onTalk: (String) -> Void = { _ in }
    /// Called when a bird is picked, with its name.
    var onPick: (String) -> Void = { _ in }
    /// Called when a typed question is sent.
    var onAsk: (String) -> Void = { _ in }
    /// Called when typing starts, so listening can stop.
    var onTyping: () -> Void = {}
    /// Called when Escape is pressed while the panel is open.
    var onEscape: () -> Void = {}

    /// Called with the list of birds each time panel.html loads.
    var onBirds: ([Bird]) -> Void = { _ in }

    private let glass = NSGlassEffectView()
    private let web: PanelWebView
    private var watcher: Timer?
    private var loadedVersion: Date?
    private var typingField = NSRect.zero
    private var escapeMonitor: Any?

    private(set) var isShown = false
    private var shortcutHint = ShortcutChoice.default.panelHint
    private var shortcutSpoken = ShortcutChoice.default.spokenName + " from any app"

    override init() {
        window = DraggablePanel.make(size: NSSize(width: 372, height: 160))
        window.hasShadow = true

        let settings = WKWebViewConfiguration()
        web = PanelWebView(frame: NSRect(x: 0, y: 0, width: 372, height: 160), configuration: settings)
        super.init()

        // Measure the page's #panel box, so the glass always matches it.
        let measure = """
        (() => {
          const box = document.getElementById("panel");
          if (!box) return;
          const report = () => {
            const r = box.getBoundingClientRect();
            webkit.messageHandlers.size.postMessage(
              { w: r.width, h: r.height, corners: parseFloat(getComputedStyle(box).borderTopLeftRadius) || 0 });
          };
          new ResizeObserver(report).observe(box);
          report();
        })();
        """
        settings.userContentController.addUserScript(
            WKUserScript(source: measure, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        settings.userContentController.add(WeakHandler(self), name: "size")
        settings.userContentController.add(WeakHandler(self), name: "talk")
        settings.userContentController.add(WeakHandler(self), name: "pick")

        settings.userContentController.add(WeakHandler(self), name: "birds")
        settings.userContentController.add(WeakHandler(self), name: "ask")
        settings.userContentController.add(WeakHandler(self), name: "copy")
        settings.userContentController.add(WeakHandler(self), name: "focus")
        settings.userContentController.add(WeakHandler(self), name: "typing")
        settings.userContentController.add(WeakHandler(self), name: "escape")
        settings.userContentController.add(WeakHandler(self), name: "field")

        window.becomesKeyOnlyIfNeeded = false
        window.ownsPointer = { [weak self] event in self?.isInTypingField(event) ?? false }
        window.onEscape = { [weak self] in self?.onEscape() }

        web.navigationDelegate = self
        web.setValue(false, forKey: "drawsBackground")   // let the glass show through
        web.autoresizingMask = [.width, .height]
        glass.style = .clear
        glass.contentView = web
        window.contentView = glass

        blockInternetThenLoad()
    }

    // MARK: Showing and hiding

    func show() {
        reloadIfChanged()
        isShown = true
        window.alphaValue = 0
        window.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.16; window.animator().alphaValue = 1 }
        // While the panel is open, notice when panel.html has been saved.
        watcher = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in self?.reloadIfChanged() }
        watchEscape()
    }

    /// Show the current shortcut under the panel, or hide the line when it is off.
    func setShortcutHint(_ choice: ShortcutChoice) {
        shortcutHint = choice.panelHint
        shortcutSpoken = choice.enabled ? "\(choice.spokenName) from any app" : "Shortcut off"
        applyShortcutHint()
    }

    private func applyShortcutHint() {
        web.callAsyncJavaScript("if (window.showShortcut) showShortcut(hint, spoken)",
                                arguments: ["hint": shortcutHint, "spoken": shortcutSpoken],
                                in: nil, in: .page)
    }

    /// Puts the keyboard in the question field without bringing Orbs in front of the other app.
    func focusAsk() {
        takeKeyboard()
        web.evaluateJavaScript("document.getElementById('ask') && document.getElementById('ask').focus()")
    }

    func hide() {
        isShown = false
        watcher?.invalidate()
        stopWatchingEscape()
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.12; window.animator().alphaValue = 0 }) { [weak self] in
            guard let self, !self.isShown else { return }
            self.window.orderOut(nil)
        }
    }

    // MARK: Loading panel.html

    private var page: URL? { Look.url("panel.html") }

    private func version(of url: URL) -> Date? {
        try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date
    }

    private func reloadIfChanged() {
        guard canLoad, let page, let now = version(of: page), now != loadedVersion else { return }
        loadedVersion = now
        web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())   // so it can use the art folder
    }

    private var canLoad = false

    /// The page may never contact the internet, whatever is written in it.
    private func blockInternetThenLoad() {
        let blocked = ["^https?://", "^wss?://", "^ftp://"]
        let rule = "[" + blocked.map { #"{"trigger":{"url-filter":"\#($0)"},"action":{"type":"block"}}"# }.joined(separator: ",") + "]"
        WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "no-internet", encodedContentRuleList: rule) { [weak self] list, error in
            guard let self else { return }
            guard let list else { NSLog("Orbs: could not block internet access, so the panel stays empty: \(String(describing: error))"); return }
            self.web.configuration.userContentController.add(list)
            self.canLoad = true
            self.reloadIfChanged()
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.request.url?.isFileURL == true ? .allow : .cancel)
    }

    // MARK: Talking with the page

    private var state = Conversation.State()

    /// Hands the latest news to showState() in panel.html.
    func show(_ new: Conversation.State) {
        state = new
        web.callAsyncJavaScript("if (window.showState) showState({ mode, who, words, answer, note })",
                                arguments: ["mode": new.mode.rawValue, "who": new.who, "words": new.words, "answer": new.answer, "note": new.note],
                                in: nil, in: .page)
    }

    // After panel.html is reloaded, put everything back.
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        show(state)
        applyShortcutHint()
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "talk", let name = message.body as? String { onTalk(name) }
        if message.name == "pick", let name = message.body as? String { onPick(name) }
        if message.name == "birds", let list = message.body as? [[String: Any]] { onBirds(list.compactMap(Bird.init)) }
        if message.name == "ask", let text = message.body as? String { onAsk(text) }
        if message.name == "typing" { onTyping() }
        if message.name == "escape" { onEscape() }
        if message.name == "focus" { takeKeyboard() }
        if message.name == "copy" { copyAnswer() }
        if message.name == "field" { rememberTypingField(message.body) }
        if message.name == "size", let m = message.body as? [String: Double],
           let w = m["w"], let h = m["h"], w > 20, h > 20 {
            glass.cornerRadius = m["corners"] ?? 0
            window.setContentSize(NSSize(width: w.rounded(.up), height: h.rounded(.up)))
            window.invalidateShadow()
            onResize()
        }
    }

    /// Makes the panel the key window so the text field can take typing, without activating Orbs.
    private func takeKeyboard() {
        window.makeKey()
        window.makeFirstResponder(web)
    }

    /// Copies the finished answer through the Mac's clipboard, not the web view.
    private func copyAnswer() {
        guard PanelInput.canCopy(answer: state.answer, mode: state.mode.rawValue) else { return }
        let text = PanelInput.copyText(from: state.answer)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func rememberTypingField(_ body: Any) {
        guard let m = body as? [String: Any] else { return }
        func number(_ key: String) -> Double? {
            (m[key] as? Double) ?? (m[key] as? NSNumber)?.doubleValue
        }
        guard let x = number("x"), let y = number("y"), let w = number("w"), let h = number("h") else { return }
        // The page measures from the top left. AppKit measures from the bottom left.
        typingField = NSRect(x: x, y: web.bounds.height - y - h, width: w, height: h)
    }

    private func isInTypingField(_ event: NSEvent) -> Bool {
        guard typingField.width > 1, typingField.height > 1 else { return false }
        return typingField.contains(web.convert(event.locationInWindow, from: nil))
    }

    private func watchEscape() {
        stopWatchingEscape()
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isShown, event.keyCode == 53 else { return event }
            self.onEscape()
            return nil
        }
    }

    private func stopWatchingEscape() {
        if let escapeMonitor { NSEvent.removeMonitor(escapeMonitor) }
        escapeMonitor = nil
    }
}

/// The page reacts to the first click, even while another app is in front.
final class PanelWebView: WKWebView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) { menu.removeAllItems() }
}

/// Web views hold on to their message handler. This keeps that from causing a leak.
private final class WeakHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        target?.userContentController(c, didReceive: m)
    }
}
