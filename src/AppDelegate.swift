import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {

    private var controller: MarkdownWindowController!
    private var recentMenu: NSMenu!
    private var pendingLaunchURLs: [URL] = []
    private let appName = "MDViewer Lite"

    // MARK: lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        controller = MarkdownWindowController()
        buildMenu()
        controller.showWindow(nil)
        if controller.window?.frameAutosaveName == nil { controller.window?.center() }
        NSApp.activate(ignoringOtherApps: true)

        if !pendingLaunchURLs.isEmpty {
            openURLs(pendingLaunchURLs)
            pendingLaunchURLs = []
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if controller == nil { pendingLaunchURLs.append(contentsOf: urls) }
        else { openURLs(urls) }
    }

    private func openURLs(_ urls: [URL]) {
        guard let url = urls.first(where: { !$0.hasDirectoryPath }) ?? urls.first else { return }
        controller.showWindow(nil)
        controller.open(url)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { controller?.showWindow(nil) }
        return true
    }

    // MARK: actions

    @objc func openDocument(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.message = "Markdown ファイルを選択"
        panel.prompt = "開く"
        panel.begin { [weak self] resp in
            if resp == .OK, let u = panel.url {
                self?.controller.showWindow(nil)
                self?.controller.open(u)
            }
        }
    }

    @objc func openRecentFile(_ sender: NSMenuItem) {
        if let u = sender.representedObject as? URL {
            controller.showWindow(nil)
            controller.open(u)
        }
    }

    @objc func clearRecents(_ sender: Any?) {
        NSDocumentController.shared.clearRecentDocuments(nil)
    }

    @objc func showAbout(_ sender: Any?) {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let credits = NSAttributedString(
            string: "超軽量 Markdown ビュワー\nネイティブ AppKit + WKWebView",
            attributes: [.font: NSFont.systemFont(ofSize: 11),
                         .foregroundColor: NSColor.secondaryLabelColor])
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: appName,
            .applicationVersion: version,
            .credits: credits,
            .init(rawValue: "Copyright"): "軽量・洗練・柔らか"
        ])
    }

    @objc func showHelp(_ sender: Any?) {
        let a = NSAlert()
        a.messageText = "\(appName) の使い方"
        a.informativeText = """
        • ファイルを開く: ⌘O / ウインドウへドラッグ＆ドロップ / Finder で「このアプリで開く」
        • 表示中のファイルは保存すると自動で更新されます（ライブリロード）
        • 文字サイズ: ⌘+ / ⌘− / ⌘0
        • 再読み込み: ⌘R　プリント: ⌘P
        • 外部リンクはブラウザで、ローカルの .md はこのアプリで開きます
        """
        a.addButton(withTitle: "OK")
        a.runModal()
    }

    // MARK: menu construction

    private func buildMenu() {
        let mainMenu = NSMenu()

        // --- App menu ---
        let appItem = NSMenuItem(); mainMenu.addItem(appItem)
        let appMenu = NSMenu(); appItem.submenu = appMenu
        add(appMenu, "\(appName) について", #selector(showAbout(_:)), target: self)
        appMenu.addItem(.separator())
        let servicesMenu = NSMenu()
        let servicesItem = NSMenuItem(title: "サービス", action: nil, keyEquivalent: "")
        servicesItem.submenu = servicesMenu
        appMenu.addItem(servicesItem)
        NSApp.servicesMenu = servicesMenu
        appMenu.addItem(.separator())
        add(appMenu, "\(appName) を隠す", #selector(NSApplication.hide(_:)), key: "h")
        let hideOthers = add(appMenu, "ほかを隠す", #selector(NSApplication.hideOtherApplications(_:)), key: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        add(appMenu, "すべてを表示", #selector(NSApplication.unhideAllApplications(_:)))
        appMenu.addItem(.separator())
        add(appMenu, "\(appName) を終了", #selector(NSApplication.terminate(_:)), key: "q")

        // --- File menu ---
        let fileItem = NSMenuItem(); mainMenu.addItem(fileItem)
        let fileMenu = NSMenu(title: "ファイル"); fileItem.submenu = fileMenu
        add(fileMenu, "開く…", #selector(openDocument(_:)), key: "o", target: self)
        let recentItem = NSMenuItem(title: "最近使った項目", action: nil, keyEquivalent: "")
        recentMenu = NSMenu(title: "最近使った項目")
        recentMenu.delegate = self
        recentItem.submenu = recentMenu
        fileMenu.addItem(recentItem)
        fileMenu.addItem(.separator())
        add(fileMenu, "閉じる", #selector(NSWindow.performClose(_:)), key: "w")
        add(fileMenu, "プリント…", #selector(MarkdownWindowController.printDocument(_:)), key: "p", target: controller)

        // --- Edit menu (so text can be selected / copied) ---
        let editItem = NSMenuItem(); mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "編集"); editItem.submenu = editMenu
        add(editMenu, "コピー", #selector(NSText.copy(_:)), key: "c")
        add(editMenu, "すべてを選択", #selector(NSText.selectAll(_:)), key: "a")

        // --- View menu ---
        let viewItem = NSMenuItem(); mainMenu.addItem(viewItem)
        let viewMenu = NSMenu(title: "表示"); viewItem.submenu = viewMenu
        add(viewMenu, "再読み込み", #selector(MarkdownWindowController.reloadDocument(_:)), key: "r", target: controller)
        viewMenu.addItem(.separator())
        add(viewMenu, "拡大", #selector(MarkdownWindowController.zoomIn(_:)), key: "+", target: controller)
        add(viewMenu, "縮小", #selector(MarkdownWindowController.zoomOut(_:)), key: "-", target: controller)
        add(viewMenu, "実際のサイズ", #selector(MarkdownWindowController.zoomReset(_:)), key: "0", target: controller)
        viewMenu.addItem(.separator())
        let fs = add(viewMenu, "フルスクリーンにする", #selector(NSWindow.toggleFullScreen(_:)), key: "f")
        fs.keyEquivalentModifierMask = [.command, .control]

        // --- Window menu ---
        let windowItem = NSMenuItem(); mainMenu.addItem(windowItem)
        let windowMenu = NSMenu(title: "ウインドウ"); windowItem.submenu = windowMenu
        add(windowMenu, "しまう", #selector(NSWindow.performMiniaturize(_:)), key: "m")
        add(windowMenu, "拡大/縮小", #selector(NSWindow.performZoom(_:)))
        NSApp.windowsMenu = windowMenu

        // --- Help menu ---
        let helpItem = NSMenuItem(); mainMenu.addItem(helpItem)
        let helpMenu = NSMenu(title: "ヘルプ"); helpItem.submenu = helpMenu
        add(helpMenu, "\(appName) の使い方", #selector(showHelp(_:)), target: self)
        NSApp.helpMenu = helpMenu

        NSApp.mainMenu = mainMenu
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector?,
                     key: String = "", target: AnyObject? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        if let target { item.target = target }
        menu.addItem(item)
        return item
    }

    // MARK: recent documents submenu (rebuilt on open)

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === recentMenu else { return }
        menu.removeAllItems()
        let urls = NSDocumentController.shared.recentDocumentURLs
        if urls.isEmpty {
            let none = NSMenuItem(title: "なし", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
            return
        }
        for url in urls {
            let item = NSMenuItem(title: url.lastPathComponent,
                                  action: #selector(openRecentFile(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = url
            item.toolTip = url.path
            menu.addItem(item)
        }
        menu.addItem(.separator())
        add(menu, "メニューをクリア", #selector(clearRecents(_:)), target: self)
    }
}
