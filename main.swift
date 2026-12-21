// SPDX-License-Identifier: AGPL-3.0-or-later
import AppKit
import WebKit

final class Pad: NSView {
    weak var web: WKWebView?
    private var slots = [NSObject: Int]()

    func reset() {
        slots.removeAll()
        web?.evaluateJavaScript("window.padFrame([])", completionHandler: nil)
    }

    private func report(_ event: NSEvent) {
        guard !isHidden else { return }
        let touches = event.touches(matching: .touching, in: self)
        let live = Set(touches.map { $0.identity as! NSObject })
        slots = slots.filter { live.contains($0.key) }
        var rows = [[Int]]()
        for touch in touches {
            let key = touch.identity as! NSObject
            if slots[key] == nil {
                slots[key] = (0..<5).first { !slots.values.contains($0) }
            }
            guard let id = slots[key] else { continue }
            let p = touch.normalizedPosition
            rows.append([id, Int((10000 * p.x).rounded()), Int((10000 * (1 - p.y)).rounded())])
        }
        rows.sort { $0[0] < $1[0] }
        web?.evaluateJavaScript("window.padFrame(\(rows))", completionHandler: nil)
    }

    override func touchesBegan(with event: NSEvent) { report(event) }
    override func touchesMoved(with event: NSEvent) { report(event) }
    override func touchesEnded(with event: NSEvent) { report(event) }
    override func touchesCancelled(with event: NSEvent) { reset() }
}

final class Host: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    let pad = Pad(frame: .zero)
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 760),
                          styleMask: [.titled, .closable, .resizable, .miniaturizable],
                          backing: .buffered, defer: false)
    let url = URL(string: "http://127.0.0.1:18765/")!

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        let appMenu = NSMenu()
        let appItem = NSMenuItem()
        menu.addItem(appItem)
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "退出 MacKVM", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "编辑")
        let editItem = NSMenuItem()
        menu.addItem(editItem)
        editItem.submenu = edit
        for (name, selector, key) in [("剪切","cut:","x"),("拷贝","copy:","c"),
                                      ("粘贴","paste:","v"),("全选","selectAll:","a")] {
            edit.addItem(withTitle: name, action: NSSelectorFromString(selector), keyEquivalent: key)
        }
        NSApp.mainMenu = menu
        let config = WKWebViewConfiguration()
        config.userContentController.add(self, name: "pad")
        let root = window.contentView!
        let web = WKWebView(frame: root.bounds, configuration: config)
        web.autoresizingMask = [.width, .height]
        web.navigationDelegate = self
        root.addSubview(web)
        pad.web = web
        pad.allowedTouchTypes = [.indirect]
        pad.wantsRestingTouches = true
        pad.isHidden = true
        root.addSubview(pad)
        window.title = "MacKVM"
        window.minSize = NSSize(width: 480, height: 520)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        web.load(URLRequest(url: url))
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(navigationAction.request.url == url ? .allow : .cancel)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.frameInfo.request.url == url,
              let a = message.body as? [NSNumber], a.count == 5, let root = window.contentView else { return }
        let v = a.map { CGFloat($0.doubleValue) }
        pad.frame = NSRect(x: v[1], y: root.bounds.height - v[2] - v[4], width: v[3], height: v[4])
        pad.isHidden = !a[0].boolValue
        if pad.isHidden { pad.reset() }
    }

    func applicationDidResignActive(_ notification: Notification) {
        pad.reset()
        pad.web?.evaluateJavaScript("stopAll()", completionHandler: nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
let host = Host()
app.delegate = host
app.setActivationPolicy(.regular)
app.run()
