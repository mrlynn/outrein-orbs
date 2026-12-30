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

    /// Called with the list of birds each time panel.html loads.
    var onBirds: ([Bird]) -> Void = { _ in }

    private let glass = NSGlassEffectView()
    private let web: PanelWebView
    private var watcher: Timer?
    private var loadedVersion: Date?

    private(set) var isShown = false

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
    }

    func hide() {
        isShown = false
        watcher?.invalidate()
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.12; window.animator().alphaValue = 0 }) { [weak self] in
            guard let self, !self.isShown else { return }
            self.window.orderOut(nil)
        }
    }

    // MARK: Loading panel.html

    /// First choice: panel.html beside Orbs.app. If it is missing: the copy inside the app.
    private var page: URL? {
        let beside = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("panel.html")
        if FileManager.default.fileExists(atPath: beside.path) { return beside }
        return Bundle.main.url(forResource: "panel", withExtension: "html")
    }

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
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { show(state) }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "talk", let name = message.body as? String { onTalk(name) }
        if message.name == "pick", let name = message.body as? String { onPick(name) }
        if message.name == "birds", let list = message.body as? [[String: Any]] { onBirds(list.compactMap(Bird.init)) }
        if message.name == "size", let m = message.body as? [String: Double],
           let w = m["w"], let h = m["h"], w > 20, h > 20 {
            glass.cornerRadius = m["corners"] ?? 0
            window.setContentSize(NSSize(width: w.rounded(.up), height: h.rounded(.up)))
            window.invalidateShadow()
            onResize()
        }
    }
}

/// The page reacts to the first click, even while another app is in front.
final class PanelWebView: WKWebView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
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
