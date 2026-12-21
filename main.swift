// SPDX-License-Identifier: AGPL-3.0-or-later
import AppKit

// Quartz exposes window geometry in points, measured from the top of the primary screen.
// Never request an image, a screen recording session, or another application's title.
func receiver(_ sample: NSWindow?, controls: NSWindow) -> Target? {
    guard let top = NSScreen.screens.first?.frame.maxY,
          let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                  kCGNullWindowID) as? [[String:Any]] else { return nil }
    var covers = [CGRect]()
    for w in windows {
        guard let pid = w[kCGWindowOwnerPID as String] as? Int32,
              let wid = w[kCGWindowNumber as String] as? UInt32,
              let layer = w[kCGWindowLayer as String] as? Int, layer == 0,
              let d = w[kCGWindowBounds as String] as? [String:NSNumber],
              let x = d["X"]?.doubleValue, let y = d["Y"]?.doubleValue,
              let width = d["Width"]?.doubleValue, let height = d["Height"]?.doubleValue,
              width > 1, height > 1 else { continue }
        let r = CGRect(x:x, y:y, width:width, height:height)
        let own = pid == ProcessInfo.processInfo.processIdentifier
        let demo = sample.map { own && $0.windowNumber == Int(wid) } ?? false
        if own && !demo { continue }
        if demo || (sample == nil && width >= 100 && height >= 100 &&
            NSRunningApplication(processIdentifier: pid)?.bundleURL?.path == "/System/Library/CoreServices/AirPlay Receiver.app") {
            let frame = appKitRect(r, top: top)
            guard !covers.contains(where: { $0.intersects(r) }), !controls.frame.intersects(frame),
                  NSScreen.screens.contains(where: { $0.frame.contains(frame) }) else { return nil }
            return Target(pid: pid, id: wid, rect: r)
        }
        covers.append(r)
    }
    return nil
}

final class Controller: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let controls = NSWindow(contentRect: NSRect(x:0,y:0,width:316,height:384),
                            styleMask:[.titled,.closable], backing:.buffered, defer:false)
    let overlay = Overlay(contentRect: .zero, styleMask: [.borderless], backing:.buffered, defer:false)
    let surface = Surface()
    let mode = NSSegmentedControl(labels:["鼠标 / Skydive","触控板"], trackingMode:.selectOne, target:nil, action:nil)
    let orient = NSPopUpButton()
    let field = NSTextField()
    let status = NSTextField(wrappingLabelWithString:"")
    let arm = NSButton()
    var sample: NSWindow?
    var target: Target?
    let whole = CGRect(x:0,y:0,width:1,height:1)
    var crop = CGRect(x:0,y:0,width:1,height:1)
    var corner: CGPoint?
    var armed = false
    var timer: Timer?
    var monitor: Any?
    var lastSent = 0.0
    var fd: Int32 = -1
    var busy = false
    var buffer = Buffer()
    var failed = false
    let io = DispatchQueue(label:"MacKVM.serial")

    func applicationDidFinishLaunching(_ note: Notification) {
        let args = Array(CommandLine.arguments.dropFirst())
        if args == ["--demo"] || args == ["--smoke"] {
            let s = NSWindow(contentRect:NSRect(x:0,y:0,width:330,height:520),
                             styleMask:[.titled,.resizable,.miniaturizable],backing:.buffered,defer:false)
            s.title = "离线测试 · 无设备输入"
            s.backgroundColor = NSColor(calibratedRed:0.09,green:0.18,blue:0.22,alpha:1)
            let label = NSTextField(labelWithString:"在这里测试点击、拖动和多指")
            label.textColor = .white
            label.frame = NSRect(x:30,y:250,width:270,height:32)
            s.contentView?.addSubview(label)
            s.center()
            s.orderFront(nil)
            sample = s
        } else if args.count == 2 && args[0] == "--serial" && args[1].hasPrefix("/dev/cu.") &&
                  !args[1].dropFirst(5).contains("/") {
            fd = kvm_open(args[1])
            if fd < 0 { fputs("无法打开串口，请核对路径或关闭占用程序。\n", stderr); exit(1) }
        } else if !args.isEmpty && args != ["--preview"] {
            fputs("MacKVM [--preview | --demo | --serial /dev/cu.usbmodem…]\n",stderr); exit(2)
        }
        let menu = NSMenu()
        let root = NSMenuItem()
        menu.addItem(root)
        root.submenu = NSMenu()
        root.submenu?.addItem(withTitle:"退出",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit = NSMenuItem()
        menu.addItem(edit)
        edit.submenu = NSMenu(title:"编辑")
        for (name,selector,key) in [("剪切","cut:","x"),("复制","copy:","c"),("粘贴","paste:","v"),("全选","selectAll:","a")] {
            edit.submenu?.addItem(withTitle:name,action:NSSelectorFromString(selector),keyEquivalent:key)
        }
        NSApp.mainMenu = menu
        controls.title = fd < 0 ? "MacKVM · 预览（无串口）" : "MacKVM · USB HID"
        controls.delegate = self
        controls.isReleasedWhenClosed = false
        controls.level = .floating
        if let screen = NSScreen.main {
            controls.setFrameTopLeftPoint(NSPoint(x:screen.visibleFrame.minX+12,y:screen.visibleFrame.maxY-20))
        }
        func place(_ view:NSView,_ y:Int,_ x:Int = 16,_ width:Int = 284,_ height:Int = 30) {
            view.frame = NSRect(x:x,y:y,width:width,height:height)
            controls.contentView!.addSubview(view)
        }
        mode.selectedSegment = 0
        mode.target = self
        mode.action = #selector(options)
        place(mode,340)
        orient.addItems(withTitles:["竖屏","横屏向右","横屏向左","竖屏倒置"])
        orient.target = self
        orient.action = #selector(options)
        place(orient,305)
        place(NSButton(title:"两点校准",target:self,action:#selector(calibrate)),267,16,138)
        place(NSButton(title:"清除校准",target:self,action:#selector(resetCrop)),267,160,140)
        arm.title = "启用控制"
        arm.bezelStyle = .rounded
        arm.target = self
        arm.action = #selector(toggle)
        place(arm,227)
        for (i,title) in ["主屏","返回","退格","回车"].enumerated() {
            let b = NSButton(title:title,target:self,action:#selector(key(_:)))
            b.tag = i
            place(b,187,16+i*72,68)
        }
        field.placeholderString = "文字 · 最多 128 UTF-8 字节"
        place(field,151,16,212,26)
        place(NSButton(title:"发送",target:self,action:#selector(typeText)),149,232,68)
        place(status,65,18,280,74)
        status.stringValue = "让投屏窗口完整可见，移开控制面板。确认蓝牙与投屏是同一台设备。"
        place(NSTextField(labelWithString:"Esc 停止   ·   ⌥ 拖动模拟双指"),28)
        overlay.isOpaque = false
        overlay.backgroundColor = .clear
        overlay.hasShadow = false
        overlay.level = .floating
        overlay.hidesOnDeactivate = true
        overlay.contentView = surface
        surface.allowedTouchTypes = [.indirect]
        surface.wantsRestingTouches = true
        surface.onFrame = { [weak self] p in self?.input(p) }
        surface.onCancel = { [weak self] in self?.stop("触控取消") }
        surface.onCorner = { [weak self] p in self?.pick(p) }
        monitor = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] e in
            if e.keyCode == 53 { self?.stop("已停止"); return nil }
            return e
        }
        controls.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        let t = Timer(timeInterval:0.05,repeats:true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t,forMode:.common)
        timer = t
        if args == ["--smoke"], let s = sample {
            let v = NSScreen.main!.visibleFrame
            s.setFrame(CGRect(x:v.maxX-350,y:v.minY+24,width:310,height:420),display:true)
            DispatchQueue.main.asyncAfter(deadline:.now()+1) {
                guard self.current != nil else { fputs("Demo window not found\n",stderr); exit(1) }
                self.toggle()
                guard self.armed && self.overlay.isVisible && self.overlay.frame == s.frame &&
                      self.surface.bounds.size == s.frame.size else { exit(2) }
                s.setFrameOrigin(NSPoint(x:s.frame.minX-12,y:s.frame.minY+10))
                DispatchQueue.main.asyncAfter(deadline:.now()+0.3) {
                    guard self.armed && self.overlay.frame == s.frame else { exit(5) }
                    let point = NSPoint(x:self.surface.bounds.width/4,y:self.surface.bounds.height/4)
                    let event = NSEvent.mouseEvent(with:.leftMouseDown,location:point,modifierFlags:[.option],
                        timestamp:0,windowNumber:self.overlay.windowNumber,context:nil,eventNumber:1,
                        clickCount:1,pressure:1)!
                    self.surface.mouseDown(with:event)
                    guard snapshot(self.surface.dots) == "mt 0 2500 7500 1 7500 2500" else { exit(3) }
                    s.orderOut(nil)
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.3) {
                        guard !self.active && !self.overlay.isVisible && self.surface.dots.isEmpty else { exit(4) }
                        print("Demo window tracking, Option-drag and release passed")
                        exit(0)
                    }
                }
            }
        }
    }

    var current: Target? { receiver(sample, controls:controls) }
    var active: Bool { armed || surface.calibrating }
    func show(_ t:Target) {
        guard let top = NSScreen.screens.first?.frame.maxY else { return }
        let rect = insetFrame(t.rect, surface.calibrating ? whole : crop)
        overlay.setFrame(appKitRect(rect,top:top),display:true)
        overlay.orderFront(nil)
    }
    func tick() {
        guard active else { return }
        guard NSApp.isActive, let old = target, let t = current, old.matches(t) else {
            stop("窗口丢失、被遮挡或失焦，已停止"); return
        }
        if t.rect != old.rect {
            if surface.calibrating || !surface.dots.isEmpty || t.rect.size != old.rect.size {
                stop("尺寸或手势位置变化，请重新确认画面"); return
            }
            target = t
            show(t)
        }
        if armed && !surface.dots.isEmpty && ProcessInfo.processInfo.systemUptime - lastSent > 0.12 {
            input(surface.dots)
        }
    }
    func prepare() -> Target? {
        guard !busy && buffer.items.isEmpty && !failed else {
            status.stringValue = failed ? "串口异常，请重新连接并启动" : "正在等待串口确认"; return nil
        }
        guard let t = current else {
            status.stringValue = "未找到完整可见的 AirPlay Receiver。请切换为窗口模式，移开遮挡和控制面板。"; return nil
        }
        if let old = target, !old.matches(t) || old.rect.size != t.rect.size { crop = whole }
        target = t
        return t
    }
    @objc func toggle() {
        if active { stop("已停止"); return }
        guard let t = prepare() else { return }
        armed = true
        surface.padMode = mode.selectedSegment == 1
        arm.title = "停止控制 · Esc"
        status.stringValue = fd < 0 ? "预览中，触点不会发送到手机" : "已启用，请确认投屏画面仍在更新"
        show(t)
        enqueue("orient " + String(orient.indexOfSelectedItem))
    }
    @objc func options() { stop("模式或方向改变，请重新启用") }
    @objc func resetCrop() { stop("已清除校准"); crop = whole }
    @objc func calibrate() {
        if active { stop("请再点一次校准"); return }
        guard let t = prepare() else { return }
        corner = nil
        surface.calibrating = true
        arm.title = "取消校准"
        status.stringValue = "用鼠标点击实际画面的左上角，排除黑边和标题栏"
        show(t)
    }
    func pick(_ point:CGPoint) {
        guard let t = target, current == t else { stop("窗口已变化"); return }
        guard let a = corner else {
            corner = point
            status.stringValue = "现在点击画面的右下角"
            return
        }
        guard let selected = calibration(a,point,size:t.rect.size) else { stop("区域无效，请重新校准"); return }
        crop = selected
        stop("校准完成，点击启用控制")
    }
    @objc func key(_ button:NSButton) {
        action(["home","back","key 00 2a","key 00 28"][button.tag])
    }
    @objc func typeText() {
        let s = field.stringValue
        guard !s.isEmpty, s.utf8.count <= 128, s.rangeOfCharacter(from:.controlCharacters) == nil,
              s.rangeOfCharacter(from:.newlines) == nil else { status.stringValue = "只接受单行文字，最多 128 字节"; return }
        action("w:" + s)
    }
    func action(_ cmd:String) {
        guard armed && surface.dots.isEmpty && !busy else { return }
        guard target == current else { stop("窗口变化，已停止"); return }
        enqueue(cmd)
    }
    func input(_ points:[Finger]) {
        guard armed else { return }
        guard NSApp.isActive, target == current else { stop("投屏位置已变化，已停止"); return }
        if points.isEmpty && surface.dots.isEmpty { return }
        surface.dots = points
        lastSent = ProcessInfo.processInfo.systemUptime
        enqueue(snapshot(points),ids:points.map { $0.id })
    }
    func stop(_ message:String) {
        let wasArmed = armed
        armed = false
        surface.calibrating = false
        surface.clear()
        overlay.orderOut(nil)
        arm.title = "启用控制"
        buffer.items.removeAll()
        status.stringValue = message
        if (wasArmed || busy) && !failed && fd >= 0 { enqueue("lift") }
    }
    func enqueue(_ cmd:String, ids:[Int]? = nil) {
        if fd < 0 {
            if !cmd.hasPrefix("orient") { status.stringValue = cmd.hasPrefix("w:") ? "预览 · 文字" : "预览 · " + cmd }
            return
        }
        guard buffer.put(Pending(cmd:cmd,ids:ids)) else { stop("输入积压，已停止"); return }
        pump()
    }
    func pump() {
        guard !busy && !buffer.items.isEmpty && !failed else { return }
        let item = buffer.items.removeFirst()
        if item.cmd != "lift" && (!armed || !NSApp.isActive || current != target ||
            ProcessInfo.processInfo.systemUptime - item.created > 0.25) {
            stop("窗口或输入已过期，已停止"); return
        }
        busy = true
        let port = fd
        io.async {
            let result = kvm_send(port,item.cmd)
            if result != 0 { _ = kvm_send(port,"lift") }
            DispatchQueue.main.async {
                self.busy = false
                if result != 0 {
                    self.failed = true
                    self.stop("串口超时或固件拒绝输入。检查蓝牙及固件后重启。")
                } else { self.pump() }
            }
        }
    }
    func applicationDidResignActive(_ notification:Notification) {
        if active { stop("已切换应用，控制暂停") }
    }
    func windowWillClose(_ notification: Notification) { NSApp.terminate(nil) }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
    func applicationWillTerminate(_ note:Notification) {
        timer?.invalidate()
        if fd >= 0 {
            let port = fd
            let lift = armed || busy
            io.sync {
                if lift { _ = kvm_send(port,"lift") }
                close(port)
            }
        }
    }
}

let app = NSApplication.shared
let controller = Controller()
app.delegate = controller
app.setActivationPolicy(.regular)
app.run()
