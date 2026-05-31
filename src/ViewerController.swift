import Cocoa
import WebKit
import UniformTypeIdentifiers

// Extensions we treat as "openable as text/markdown".
let kMarkdownExtensions: Set<String> = [
    "md", "markdown", "mdown", "mkd", "mkdn", "markdn",
    "mdtext", "mdtxt", "text", "txt", "rmd", "qmd", ""
]

// MARK: - Serve local images (and other relative resources) to the web view.
// The page references them as  mdv-img://local/<absolute-path>  and Swift,
// which has full disk access, reads the bytes and hands them back. This avoids
// WKWebView's file:// sandbox entirely.
final class ResourceSchemeHandler: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else {
            task.didFailWithError(NSError(domain: "mdv", code: -1)); return
        }
        let path = url.path.isEmpty ? "/" : url.path     // already percent-decoded
        let fileURL = URL(fileURLWithPath: path)
        do {
            let data = try Data(contentsOf: fileURL)
            let mime = UTType(filenameExtension: fileURL.pathExtension)?.preferredMIMEType
                ?? "application/octet-stream"
            let resp = URLResponse(url: url, mimeType: mime,
                                   expectedContentLength: data.count, textEncodingName: nil)
            task.didReceive(resp)
            task.didReceive(data)
            task.didFinish()
        } catch {
            task.didFailWithError(error)
        }
    }
    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

// MARK: - WKWebView that accepts dropped Markdown files.
final class DropWebView: WKWebView {
    var onDropFile: ((URL) -> Void)?

    func enableDrops() { registerForDraggedTypes([.fileURL]) }

    override func draggingEntered(_ s: NSDraggingInfo) -> NSDragOperation {
        droppableURL(s) != nil ? .copy : super.draggingEntered(s)
    }
    override func draggingUpdated(_ s: NSDraggingInfo) -> NSDragOperation {
        droppableURL(s) != nil ? .copy : super.draggingUpdated(s)
    }
    override func prepareForDragOperation(_ s: NSDraggingInfo) -> Bool {
        droppableURL(s) != nil ? true : super.prepareForDragOperation(s)
    }
    override func performDragOperation(_ s: NSDraggingInfo) -> Bool {
        if let u = droppableURL(s) { onDropFile?(u); return true }
        return super.performDragOperation(s)
    }
    private func droppableURL(_ s: NSDraggingInfo) -> URL? {
        let opts: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        guard let urls = s.draggingPasteboard.readObjects(forClasses: [NSURL.self],
                                                          options: opts) as? [URL],
              let u = urls.first, !u.hasDirectoryPath else { return nil }
        return kMarkdownExtensions.contains(u.pathExtension.lowercased()) ? u : nil
    }
}

// MARK: - Transparent strip overlaid on the translucent toolbar so that dragging
// the whole bar moves the window. It starts the move explicitly from mouseDown via
// performDrag(with:), so it does NOT depend on isMovableByWindowBackground (which
// mouseDownCanMoveWindow alone would). It is added as a *subview of the WKWebView*
// (not a sibling) because WKWebView composites its web content above sibling views
// and would otherwise eat these clicks. File drops fall through to the enclosing
// DropWebView and the traffic-light buttons live in the titlebar container above,
// so both still work.
final class TitlebarDragView: NSView {
    override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// MARK: - The single viewer window.
final class MarkdownWindowController: NSWindowController, WKNavigationDelegate, NSWindowDelegate {

    private var webView: DropWebView!
    private(set) var fileURL: URL?
    private var templateReady = false
    private var pendingURL: URL?

    // Matches the frosted toolbar height (--titlebar) in app.css.
    private let titlebarDragHeight: CGFloat = 52

    private var fileWatch: DispatchSourceFileSystemObject?
    private var watchFD: Int32 = -1
    private var reloadWork: DispatchWorkItem?

    convenience init() {
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 860, height: 940),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .visible
        win.title = "MDViewer Lite"
        win.tabbingMode = .disallowed
        win.isReleasedWhenClosed = false
        win.minSize = NSSize(width: 480, height: 420)
        win.backgroundColor = .textBackgroundColor
        win.setFrameAutosaveName("MDViewerMainWindow")
        self.init(window: win)
        win.delegate = self
        setupWebView()
        loadTemplate()
    }

    private func setupWebView() {
        let cfg = WKWebViewConfiguration()
        cfg.setURLSchemeHandler(ResourceSchemeHandler(), forURLScheme: "mdv-img")
        let pagePrefs = WKWebpagePreferences()
        pagePrefs.allowsContentJavaScript = true
        cfg.defaultWebpagePreferences = pagePrefs

        let wv = DropWebView(frame: .zero, configuration: cfg)
        wv.navigationDelegate = self
        wv.allowsMagnification = true
        wv.allowsBackForwardNavigationGestures = false
        if #available(macOS 12.0, *) { wv.underPageBackgroundColor = .textBackgroundColor }
        wv.enableDrops()
        wv.onDropFile = { [weak self] u in self?.open(u) }
        wv.autoresizingMask = [.width, .height]
        window?.contentView = wv

        // Overlay a drag strip across the translucent toolbar region so the whole
        // bar can move the window — must be a *subview of the web view* (see
        // TitlebarDragView for why) rather than a sibling.
        let drag = TitlebarDragView()
        drag.translatesAutoresizingMaskIntoConstraints = false
        wv.addSubview(drag)
        NSLayoutConstraint.activate([
            drag.topAnchor.constraint(equalTo: wv.topAnchor),
            drag.leadingAnchor.constraint(equalTo: wv.leadingAnchor),
            drag.trailingAnchor.constraint(equalTo: wv.trailingAnchor),
            drag.heightAnchor.constraint(equalToConstant: titlebarDragHeight),
        ])

        webView = wv
    }

    private func loadTemplate() {
        guard let tpl = Bundle.main.url(forResource: "template", withExtension: "html"),
              let html = try? String(contentsOf: tpl, encoding: .utf8) else {
            webView.loadHTMLString(
                "<body style='font:15px -apple-system;padding:40px;color:#888'>template.html が見つかりません。</body>",
                baseURL: nil)
            return
        }
        webView.loadHTMLString(html, baseURL: nil)
    }

    // MARK: open / render

    func open(_ url: URL) {
        let resolved = url.resolvingSymlinksInPath()
        guard templateReady else { pendingURL = resolved; return }
        guard let text = readText(resolved) else { NSSound.beep(); return }

        let isSameFile = fileURL?.standardizedFileURL == resolved.standardizedFileURL
        fileURL = resolved
        render(text: text, baseDir: resolved.deletingLastPathComponent().path, preserve: isSameFile)
        applyTitle(resolved)
        NSDocumentController.shared.noteNewRecentDocumentURL(resolved)
        startWatching(resolved)
    }

    private func readText(_ url: URL) -> String? {
        for enc: String.Encoding in [.utf8, .shiftJIS, .japaneseEUC, .isoLatin1] {
            if let s = try? String(contentsOf: url, encoding: enc) { return s }
        }
        if let d = try? Data(contentsOf: url) { return String(decoding: d, as: UTF8.self) }
        return nil
    }

    private func render(text: String, baseDir: String, preserve: Bool) {
        let js = "window.__render(\(jsString(text)), \(jsString(baseDir)), \(preserve));"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    private func applyTitle(_ url: URL) {
        window?.title = url.lastPathComponent
        window?.representedURL = url      // proxy icon + ⌘-click path popover
    }

    // MARK: navigation delegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if !templateReady {
            templateReady = true
            if let u = pendingURL { pendingURL = nil; open(u) }
        }
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard action.navigationType == .linkActivated, let url = action.request.url else {
            decisionHandler(.allow); return
        }
        switch (url.scheme ?? "").lowercased() {
        case "http", "https", "mailto", "tel":
            NSWorkspace.shared.open(url); decisionHandler(.cancel)
        case "file":
            let ext = url.pathExtension.lowercased()
            if kMarkdownExtensions.contains(ext), FileManager.default.fileExists(atPath: url.path) {
                open(url)
            } else {
                NSWorkspace.shared.open(url)
            }
            decisionHandler(.cancel)
        default:
            decisionHandler(.allow)      // in-page anchors, etc.
        }
    }

    // MARK: live reload (watch the open file)

    private func startWatching(_ url: URL) {
        stopWatching()
        let fd = Foundation.open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        watchFD = fd
        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .delete, .rename, .link, .revoke],
            queue: .main)
        src.setEventHandler { [weak self] in self?.scheduleReload() }
        src.setCancelHandler { [weak self] in
            if let f = self?.watchFD, f >= 0 { Foundation.close(f) }
            self?.watchFD = -1
        }
        src.resume()
        fileWatch = src
    }

    private func stopWatching() { fileWatch?.cancel(); fileWatch = nil }

    private func scheduleReload() {
        reloadWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.reloadFromDisk() }
        reloadWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    private func reloadFromDisk() {
        guard let url = fileURL else { return }
        let reread = { [weak self] in
            guard let self, let u = self.fileURL, let t = self.readText(u) else { return }
            self.render(text: t, baseDir: u.deletingLastPathComponent().path, preserve: true)
            self.startWatching(u)        // re-arm (editors often replace the inode on save)
        }
        if FileManager.default.fileExists(atPath: url.path) {
            reread()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: reread)
        }
    }

    // MARK: menu actions

    @objc func reloadDocument(_ sender: Any?) { if let u = fileURL { open(u) } }
    @objc func zoomIn(_ sender: Any?)   { webView.pageZoom = min(webView.pageZoom * 1.1, 3.0) }
    @objc func zoomOut(_ sender: Any?)  { webView.pageZoom = max(webView.pageZoom / 1.1, 0.5) }
    @objc func zoomReset(_ sender: Any?) { webView.pageZoom = 1.0 }

    @objc func printDocument(_ sender: Any?) {
        let op = webView.printOperation(with: NSPrintInfo.shared)
        op.view?.frame = webView.bounds
        if let w = window {
            op.runModal(for: w, delegate: nil, didRun: nil, contextInfo: nil)
        }
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(reloadDocument(_:)), #selector(printDocument(_:)):
            return fileURL != nil
        default:
            return true
        }
    }

    // Encode a Swift string as a JS literal (incl. surrounding quotes).
    private func jsString(_ s: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [s]),
              var lit = String(data: data, encoding: .utf8) else { return "\"\"" }
        lit.removeFirst(); lit.removeLast()        // strip the [ ] of the wrapping array
        return lit
    }

    func windowWillClose(_ notification: Notification) { stopWatching() }
}
