// Ora in the notch, notch only.
//
// The real MacBook notch becomes the button for the vibe check website. A
// small borderless, see-through panel sits over the notch, above the menu bar,
// on every Space. Holding the notch stretches the glossy drip out of it; when
// it lets go, the drop falls out of the bottom of the panel and the website
// (open in the browser) catches it and plays the rest: frost, face scan, orb.
// Nothing else plays on the desktop.
//
// The panel shows the site's notch page (/notch?handoff=1) with the real notch's size, so its
// black pill sits exactly on the notch. While idle every click passes through
// except on the notch itself.
//
// The website hears the app over a WebSocket on ws://localhost:7531 (this Mac
// only): "hold" when the notch is pressed, "drop" when the drop leaves it,
// "cancel" when it is let go early. The notch only works while a vibe check
// page is open: with none, clicks on the notch pass straight through. Opening
// the app opens the website.
//
// The site is Ora, https://ora-aura.vercel.app, by default. For the sandbox:
//   defaults write com.jazlynnkurni.ora url http://localhost:3005/experiments/vibe-check

import AppKit
import Network
import WebKit

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class NotchWebView: WKWebView {
    // the first press on the notch should hold, not just focus the panel
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// a tiny WebSocket server on this Mac only, that tells open vibe check pages
/// what the notch is doing
@MainActor
final class Bridge {
    static let port: UInt16 = 7531
    private var listener: NWListener?
    private var conns: [ObjectIdentifier: NWConnection] = [:]
    var count: Int { conns.count }

    func start() {
        let params = NWParameters.tcp
        let ws = NWProtocolWebSocket.Options()
        ws.autoReplyPing = true
        params.defaultProtocolStack.applicationProtocols.insert(ws, at: 0)
        params.requiredInterfaceType = .loopback
        params.allowLocalEndpointReuse = true
        guard let port = NWEndpoint.Port(rawValue: Bridge.port), let l = try? NWListener(using: params, on: port) else {
            NSLog("[vibe-notch] could not listen on \(Bridge.port)")
            return
        }
        l.newConnectionHandler = { [weak self] c in
            DispatchQueue.main.async { self?.accept(c) }
        }
        l.start(queue: .main)
        listener = l
    }

    private func accept(_ c: NWConnection) {
        let id = ObjectIdentifier(c)
        conns[id] = c
        c.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled:
                DispatchQueue.main.async { self?.conns[id] = nil }
            default:
                break
            }
        }
        c.start(queue: .main)
        receive(c)
    }

    // keep reading so closes are noticed; pages send nothing we need
    private func receive(_ c: NWConnection) {
        c.receiveMessage { [weak self] _, _, _, error in
            DispatchQueue.main.async {
                if error != nil {
                    c.cancel()
                    return
                }
                self?.receive(c)
            }
        }
    }

    func send(_ type: String) {
        guard let data = "{\"type\":\"\(type)\"}".data(using: .utf8) else { return }
        let meta = NWProtocolWebSocket.Metadata(opcode: .text)
        let ctx = NWConnection.ContentContext(identifier: "msg", metadata: [meta])
        for c in conns.values {
            c.send(content: data, contentContext: ctx, isComplete: true, completion: .idempotent)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    private var panel: NotchPanel!
    private var web: NotchWebView!
    private var status: NSStatusItem!
    private var notchRect = NSRect.zero
    private var notchSize = CGSize(width: 184, height: 32)
    private var active = false
    private var dropped = false
    private var timer: Timer?
    private let bridge = Bridge()
    private let defaults = UserDefaults.standard

    /// the site's page; the notch page is the same address plus /notch
    private var site: String {
        let s = defaults.string(forKey: "url") ?? "https://ora-aura.vercel.app"
        return s.hasSuffix("/") ? String(s.dropLast()) : s
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        bridge.start()

        // the built-in screen, the one with the notch
        let screen = NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens[0]
        let f = screen.frame
        let top = screen.safeAreaInsets.top
        if top > 0, let l = screen.auxiliaryTopLeftArea, let r = screen.auxiliaryTopRightArea {
            notchSize = CGSize(width: f.width - l.width - r.width, height: top)
        }
        // a little slack around the notch for the press
        notchRect = NSRect(x: f.midX - notchSize.width / 2 - 8, y: f.maxY - notchSize.height - 8,
                           width: notchSize.width + 16, height: notchSize.height + 8)

        // just big enough for the hanging drip and the start of its fall
        let w: CGFloat = 420
        let h: CGFloat = 420
        let frame = NSRect(x: f.midX - w / 2, y: f.maxY - h, width: w, height: h)
        panel = NotchPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true

        let cfg = WKWebViewConfiguration()
        cfg.userContentController.add(self, name: "vibe")
        // whatever the page does (a dev error screen included), it stays
        // see-through and never covers the desktop
        let guardCSS = """
        (function(){var s=document.createElement('style');s.textContent='html,body{background:transparent!important}nextjs-portal{display:none!important}';(document.head||document.documentElement).appendChild(s);})();
        """
        cfg.userContentController.addUserScript(WKUserScript(source: guardCSS, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        web = NotchWebView(frame: NSRect(origin: .zero, size: frame.size), configuration: cfg)
        web.setValue(false, forKey: "drawsBackground")
        web.navigationDelegate = self
        web.autoresizingMask = [.width, .height]
        panel.contentView = web
        load()
        panel.orderFrontRegardless()

        buildMenu()

        // opening the app opens the website, where the notch works
        openSite(drop: false)

        // let clicks through unless the pointer is on the notch or the drip is moving
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.track() }
        }
    }

    private func load() {
        let s = "\(site)/notch?handoff=1&w=\(Int(notchSize.width.rounded()))&h=\(Int(notchSize.height.rounded()))"
        if let url = URL(string: s) {
            web.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData))
        }
    }

    private func track() {
        // the notch is only a button while the website is open
        let take = active || (bridge.count > 0 && notchRect.contains(NSEvent.mouseLocation))
        if panel.ignoresMouseEvents == take { panel.ignoresMouseEvents = !take }
    }

    private func openSite(drop: Bool) {
        // app=1 tells the page to listen for this app
        if let url = URL(string: "\(site)?app=1\(drop ? "&drop=1" : "")") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: menu bar item

    private func buildMenu() {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let b = status.button {
            b.image = NSImage(systemSymbolName: "circle.circle", accessibilityDescription: "Ora")
        }
        let menu = NSMenu()
        let open = NSMenuItem(title: "Open Ora", action: #selector(openPage), keyEquivalent: "o")
        open.target = self
        menu.addItem(open)
        let reload = NSMenuItem(title: "Reload the notch", action: #selector(reloadPage), keyEquivalent: "r")
        reload.target = self
        menu.addItem(reload)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Ora", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        status.menu = menu
    }

    @objc private func openPage() { openSite(drop: false) }
    @objc private func reloadPage() { load() }

    // MARK: page messages

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any] else { return }
        if body["drop"] as? Bool == true {
            dropped = true
            bridge.send("drop")
            return
        }
        guard let a = body["active"] as? Bool else { return }
        if a && !active {
            dropped = false
            panel.ignoresMouseEvents = false
            bridge.send("hold")
        } else if !a && active && !dropped {
            bridge.send("cancel")
        }
        active = a
    }

    // a page that fails or crashes is cleared, so nothing is left on the desktop
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { active = false }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { active = false }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        active = false
        load()
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
