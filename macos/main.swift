import Cocoa
import WebKit
import EventKit

/// 生日 → 「日历」app：优先 EventKit 直写（无弹窗），拿不到权限就退回用 Calendar 打开 .ics
class CalendarBridge: NSObject, WKScriptMessageHandler {
    weak var webView: WKWebView?
    private let store = EKEventStore()
    private let marker = "[rili:bday:"

    func userContentController(_ ucc: WKUserContentController, didReceive msg: WKScriptMessage) {
        guard let body = msg.body as? [String: Any], let cmd = body["cmd"] as? String else { return }
        switch cmd {
        case "add":
            let items = body["items"] as? [[String: Any]] ?? []
            requestAccessThen { self.sync(items: items) }
        case "openICS":
            if let ics = body["ics"] as? String { openInCalendar(ics) }
        default:
            break
        }
    }

    private func requestAccessThen(_ work: @escaping () -> Void) {
        let handle: (Bool) -> Void = { granted in
            DispatchQueue.main.async {
                if granted { work() } else { self.report(ok: false, reason: "denied") }
            }
        }
        if #available(macOS 14.0, *) {
            store.requestFullAccessToEvents { granted, _ in handle(granted) }
        } else {
            store.requestAccess(to: .event) { granted, _ in handle(granted) }
        }
    }

    /// 全量重写：先删掉上次由本 app 写的条目，再重新铺，重复点击是「同步」不是「叠加」
    private func sync(items: [[String: Any]]) {
        guard let cal = birthdayCalendar() else {
            report(ok: false, reason: "no-calendar")
            return
        }

        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyyMMdd"

        let cal2 = Calendar.current
        let now = Date()
        let from = cal2.date(byAdding: .year, value: -1, to: now) ?? now
        let to = cal2.date(byAdding: .year, value: 25, to: now) ?? now
        let pred = store.predicateForEvents(withStart: from, end: to, calendars: [cal])
        for ev in store.events(matching: pred) where (ev.notes ?? "").contains(marker) {
            try? store.remove(ev, span: .thisEvent)
        }

        var count = 0
        for it in items {
            guard let day = it["day"] as? String,
                  let start = fmt.date(from: day),
                  let end = cal2.date(byAdding: .day, value: 1, to: start) else { continue }
            let ev = EKEvent(eventStore: store)
            ev.calendar = cal
            ev.title = (it["title"] as? String) ?? "生日"
            ev.notes = it["notes"] as? String
            ev.isAllDay = true
            ev.startDate = start
            ev.endDate = end
            ev.addAlarm(EKAlarm(relativeOffset: -15 * 3600))   // 前一天 09:00
            ev.addAlarm(EKAlarm(relativeOffset: 9 * 3600))     // 当天 09:00
            if (try? store.save(ev, span: .thisEvent)) != nil { count += 1 }
        }
        report(ok: true, count: count)
    }

    private func birthdayCalendar() -> EKCalendar? {
        if let c = store.calendars(for: .event).first(where: { $0.title == "生日" }) { return c }
        guard let source = store.sources.first(where: { $0.sourceType == .local })
            ?? store.defaultCalendarForNewEvents?.source
            ?? store.sources.first else { return nil }
        let cal = EKCalendar(for: .event, eventStore: store)
        cal.title = "生日"
        cal.source = source
        do {
            try store.saveCalendar(cal, commit: true)
            return cal
        } catch {
            return nil
        }
    }

    private func openInCalendar(_ ics: String) {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("rili", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent("生日.ics")
            try ics.write(to: url, atomically: true, encoding: .utf8)
            NSWorkspace.shared.open(url)
        } catch {
            report(ok: false, reason: "write-failed")
        }
    }

    func report(ok: Bool, count: Int = 0, reason: String? = nil) {
        let r = reason.map { "\"\($0)\"" } ?? "null"
        let js = "window.rili && window.rili.onCalendarResult({ok:\(ok),count:\(count),reason:\(r)})"
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }
}

/// 接收前端 postMessage，用 NSSavePanel 落盘（WKWebView 不会处理 <a download>）
class SaveBridge: NSObject, WKScriptMessageHandler {
    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let d = message.body as? [String: Any],
              let filename = d["filename"] as? String,
              let content = d["content"] as? String else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = filename
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.begin { resp in
            guard resp == .OK, let url = panel.url else { return }
            do { try content.write(to: url, atomically: true, encoding: .utf8) }
            catch { NSSound.beep() }
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate, WKUIDelegate {
    var window: NSWindow!
    var webView: WKWebView!
    var bridge = SaveBridge()
    var calBridge = CalendarBridge()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let contentRect = NSRect(x: 0, y: 0, width: 440, height: 634)
        window = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "日历"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.backgroundColor = NSColor(red: 247/255, green: 248/255, blue: 250/255, alpha: 1)
        window.center()
        window.setFrameAutosaveName("RiliWindow6")
        window.minSize = NSSize(width: 375, height: 560)
        window.collectionBehavior.insert(.fullScreenPrimary)

        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "developerExtrasEnabled")
        config.userContentController.add(bridge, name: "saveFile")
        config.userContentController.add(calBridge, name: "addToCalendar")

        webView = WKWebView(frame: window.contentView!.bounds, configuration: config)
        webView.autoresizingMask = [.width, .height]
        webView.setValue(false, forKey: "drawsBackground")
        webView.uiDelegate = self
        calBridge.webView = webView

        if let htmlPath = Bundle.main.path(forResource: "index", ofType: "html") {
            let url = URL(fileURLWithPath: htmlPath)
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }

        window.contentView?.addSubview(webView)
        window.makeKeyAndOrderFront(nil)
        setupMenu()
    }

    // WKWebView 默认不实现 alert / confirm，不补这两个的话前端提示全部静默失效
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let a = NSAlert()
        a.messageText = message
        a.addButton(withTitle: "好")
        if let w = window {
            a.beginSheetModal(for: w) { _ in completionHandler() }
        } else {
            a.runModal()
            completionHandler()
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let a = NSAlert()
        a.messageText = message
        a.addButton(withTitle: "确定")
        a.addButton(withTitle: "取消")
        if let w = window {
            a.beginSheetModal(for: w) { r in completionHandler(r == .alertFirstButtonReturn) }
        } else {
            completionHandler(a.runModal() == .alertFirstButtonReturn)
        }
    }

    func setupMenu() {
        let mainMenu = NSMenu()

        // ── App 菜单 ──
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关于日历", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "隐藏日历", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "隐藏其他", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        appMenu.items.last?.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "显示全部", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "退出日历", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        // ── 编辑菜单（文本框里的剪切/拷贝/粘贴要靠它）──
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "编辑")
        let undo = NSMenuItem(title: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        undo.target = nil
        let redo = NSMenuItem(title: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        redo.target = nil
        editMenu.addItem(undo)
        editMenu.addItem(redo)
        editMenu.addItem(NSMenuItem.separator())
        for (title, sel, key) in [("剪切", "cut:", "x"), ("拷贝", "copy:", "c"),
                                  ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a")] {
            let it = NSMenuItem(title: title, action: Selector((sel)), keyEquivalent: key)
            it.target = nil
            editMenu.addItem(it)
        }
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        // ── 视图菜单 ──
        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "视图")
        addJSItem(viewMenu, "今天", #selector(jsToday), "t", [.command])
        viewMenu.addItem(NSMenuItem.separator())
        addJSItem(viewMenu, "上一月", #selector(jsPrev), String(UnicodeScalar(NSUpArrowFunctionKey)!), [.command, .option])
        addJSItem(viewMenu, "下一月", #selector(jsNext), String(UnicodeScalar(NSDownArrowFunctionKey)!), [.command, .option])
        viewMenu.addItem(NSMenuItem.separator())
        let full = NSMenuItem(title: "进入全屏幕", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        full.keyEquivalentModifierMask = [.command, .control]
        full.target = nil
        viewMenu.addItem(full)
        viewItem.submenu = viewMenu
        mainMenu.addItem(viewItem)

        // ── 生日菜单 ──
        let bdItem = NSMenuItem()
        let bdMenu = NSMenu(title: "生日")
        addJSItem(bdMenu, "管理生日…", #selector(jsBirthdays), "b", [.command])
        addJSItem(bdMenu, "导出日历…", #selector(jsExportICS), "e", [.command, .shift])
        bdItem.submenu = bdMenu
        mainMenu.addItem(bdItem)

        // ── 窗口菜单 ──
        let winItem = NSMenuItem()
        let winMenu = NSMenu(title: "窗口")
        let min = NSMenuItem(title: "最小化", action: #selector(NSWindow.miniaturize(_:)), keyEquivalent: "m")
        min.target = nil
        winMenu.addItem(min)
        let close = NSMenuItem(title: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        close.target = nil
        winMenu.addItem(close)
        winItem.submenu = winMenu
        mainMenu.addItem(winItem)

        NSApplication.shared.mainMenu = mainMenu
        NSApplication.shared.windowsMenu = winMenu
    }

    func addJSItem(_ menu: NSMenu, _ title: String, _ action: Selector, _ key: String, _ mask: NSEvent.ModifierFlags) {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: key)
        it.keyEquivalentModifierMask = mask
        it.target = self
        menu.addItem(it)
    }

    // ── 菜单 → 前端 ──
    func eval(_ script: String) {
        webView?.evaluateJavaScript(script, completionHandler: nil)
    }
    @objc func jsToday()      { eval("window.rili && window.rili.today()") }
    @objc func jsPrev()       { eval("window.rili && window.rili.prev()") }
    @objc func jsNext()       { eval("window.rili && window.rili.next()") }
    @objc func jsBirthdays()  { eval("window.rili && window.rili.birthdays()") }
    @objc func jsExportICS()  { eval("window.rili && window.rili.exportICS()") }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.activate(ignoringOtherApps: true)
app.run()
