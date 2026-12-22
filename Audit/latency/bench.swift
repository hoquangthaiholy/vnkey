// Cửa sổ WKWebView mở trang thử (cùng WebKit với Safari, nhưng KHÔNG phải Safari). VNKey --latency gõ vào đây.
// bench <page.html> <kind> <log.json>: tự ghi log và thoát khi nhận SIGTERM hoặc sau 180 giây.
import AppKit
import WebKit
final class App: NSObject, NSApplicationDelegate, WKScriptMessageHandler {
    var window: NSWindow!, web: WKWebView!, sig: DispatchSourceSignal!
    let a = CommandLine.arguments
    func applicationDidFinishLaunching(_ n: Notification) {
        let c = WKWebViewConfiguration()
        c.userContentController.add(self, name: "bench")
        window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 820, height: 560), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "VNKey-Latency"
        web = WKWebView(frame: .zero, configuration: c)
        window.contentView = web
        let page = URL(fileURLWithPath: a[1])
        web.loadFileURL(URL(string: page.absoluteString + "?kind=" + a[2])!, allowingReadAccessTo: page.deletingLastPathComponent())
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(web)
        NSApp.activate(ignoringOtherApps: true)
        signal(SIGTERM, SIG_IGN)
        sig = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        sig.setEventHandler { self.dump() }
        sig.resume()
        DispatchQueue.main.asyncAfter(deadline: .now() + 180) { self.dump() }
    }
    func dump() { web.evaluateJavaScript("benchDump()") { _, e in if let e { print(e); exit(1) } } }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        try? (m.body as! String).write(toFile: a[3], atomically: true, encoding: .utf8)
        exit(0)
    }
}
let app = NSApplication.shared, d = App()
app.setActivationPolicy(.regular)
app.delegate = d
app.run()
