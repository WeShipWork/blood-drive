import AppKit
import WebKit

/// Starts the log server on a free port.
func serve(_ path: String) -> (Process, Pipe, Pipe) {
    let server = Process(), out = Pipe(), err = Pipe()
    server.executableURL = URL(fileURLWithPath: appsDir + "/../../dist/drive-tools").standardizedFileURL
    server.arguments = ["web-serve", "--dir", appsDir + "/web", "--port", "0", "--log", path]
    server.standardOutput = out; server.standardError = err
    try! server.run()
    return (server, out, err)
}
func readText(_ p: Pipe) -> String { String(decoding: p.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self) }

/// A server that cannot write its log must stop like the native apps, not go on with an empty log.
func testServerWithoutLog() {
    let (bad, out, err) = serve("/nonexistent/x.log"); bad.waitUntilExit()
    check("no log: code 3, no port, one line", [String(bad.terminationStatus), readText(out), readText(err)], ["3", "", "cannot write the log /nonexistent/x.log: No such file or directory\n"])

    let folder = work + "/gone"
    try! FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: false)
    let (late, port, why) = serve(folder + "/x.log")
    let number = String(decoding: port.fileHandleForReading.availableData, as: UTF8.self).filter(\.isNumber)
    try! FileManager.default.removeItem(atPath: folder)
    var r = URLRequest(url: URL(string: "http://127.0.0.1:\(number)/log")!); r.httpMethod = "POST"; r.httpBody = Data("[{}]".utf8)
    URLSession.shared.dataTask(with: r).resume()
    wait { !late.isRunning }
    check("a log that goes away stops the server", late.isRunning, false)
    if late.isRunning { late.terminate() }; late.waitUntilExit()
    check("with code 3", [String(late.terminationStatus), readText(why)], ["3", "cannot write the log \(folder)/x.log: No such file or directory\n"])
}

/// Runs code in a page and waits for its answer.
func script(_ page: WKWebView, _ code: String) -> String {
    var got: String?
    page.callAsyncJavaScript(code, arguments: [:], in: nil, in: .page) { r in
        switch r { case .success(let v): got = plain(v is NSNull ? "null" : v); case .failure(let e): got = "error: \((e as NSError).userInfo["WKJavaScriptExceptionMessage"] ?? e)" }
    }
    wait { got != nil }; return got ?? "no answer"
}

/// Donor WebKit itself, in a window that nobody sees. The page must know where its window is.
func testWebKit(_ base: String, _ web: Reader) {
    let host = WebHost(url: URL(string: base + "?app=WebKit&page=buttons")!, title: "Donor WebKit", at: (200, 150), size: (900, 700), activate: false)
    var shown: [NSWindow] = []
    host.present = { w, _ in shown.append(w) }
    host.makeWindow(); _ = web.take()
    host.web.load(URLRequest(url: host.url))
    func placesLine(_ frame: String?) -> [String: Any] {
        var line: [String: Any]?
        wait(20) { line = web.take().last { $0["event"] as? String == "places" && $0["frame"] as? String == frame } ?? line; return line != nil }
        return line?["controls"] as? [String: Any] ?? [:]
    }
    let controls = placesLine(nil), bar = host.window.frame.height - host.window.contentLayoutRect.height
    check("a title bar", bar > 20, true)
    check("the page knows its window", script(host.web, "return [screenX, screenY, outerWidth, outerHeight]"), "[200,150,900,700]")
    check("places count from the corner of the window", controls["status"].map(plain), "[0,\(json(bar)),900,26]")
    let inside = script(host.web, "const r = document.getElementById('donate').getBoundingClientRect(); return JSON.stringify([r.left, r.top + \(json(bar)), r.width, r.height].map(round))")
    check("the place of a button", controls["donate"].map(plain), inside)
    _ = script(host.web, "document.getElementById('donate').dispatchEvent(new MouseEvent('mousedown', { screenX: 260, screenY: 250, bubbles: true })); return null")
    check("a point in the window", web.take().first { $0["event"] as? String == "mouse_down" }.map { plain([$0["x"], $0["y"], $0["screen_x"], $0["screen_y"]].map { $0 ?? "-" }) }, "[60,100,260,250]")

    _ = script(host.web, "document.getElementById('open-window').click(); return null")
    let extra = placesLine("window")
    check("Open window opens one window", [host.extras.count, shown.count], [1, 1])
    check("its controls", Set(extra.keys).intersection(["window-donate", "window-name"]).count, 2)
    if let w = host.extras.first, let view = w.contentView as? WKWebView {
        wait { !w.title.isEmpty }
        check("its size and title", "\(json(view.frame.width)),\(json(view.frame.height)) \(w.title)", "360,200 Donor frame")
        check("its places count its own title bar", extra["status"].map(plain), "[0,\(json(w.frame.height - 200)),360,26]")
        _ = script(view, "document.getElementById('window-donate').click(); return null")
        check("a press in the extra window", web.short(), ["press window-donate"])
        _ = script(view, "close(); return null"); wait { host.extras.isEmpty }
        check("the page can close it", host.extras.count, 0)
    }
}

/// Loads the real page in a web view that is in no window, and sends DOM events inside the page.
func testWeb() {
    let web = Reader(work + "/web.log")
    let (server, out, _) = serve(web.path); defer { server.terminate(); server.waitUntilExit() }
    let first = String(decoding: out.fileHandleForReading.availableData, as: UTF8.self)
    let port = first.filter(\.isNumber)
    check("the server says its port", first, "{\"port\":\(port)}\n")
    let base = "http://127.0.0.1:\(port)/"

    // The server
    func ask(_ path: String, _ body: String? = nil) -> (Int, String) {
        var r = URLRequest(url: URL(string: base + path)!), result = (0, ""), done = false
        if let body { r.httpMethod = "POST"; r.httpBody = Data(body.utf8) }
        URLSession.shared.dataTask(with: r) { d, a, _ in result = ((a as? HTTPURLResponse)?.statusCode ?? 0, String(decoding: d ?? Data(), as: UTF8.self)); done = true }.resume()
        wait { done }; return result
    }
    check("no other file is served", ["serve.py", "../README.md", "%2e%2e/README.md", "none.html"].map { ask($0).0 }, [404, 404, 404, 404])
    check("bad lines are refused", [ask("log", "{}").0, ask("log", "x").0, ask("other", "[]").0], [400, 400, 404])
    check("a good line", ask("log", "[{\"kind\":\"control\",\"event\":\"input\",\"value\":\"é🩸\"}]").0, 200)
    check("the server numbers it", web.take().map(plain).count, 1)

    check("half of an emoji keeps its line", ask("log", "[{\"key\":\"\\ud83e\"},{\"key\":\"\\ud83e\\udd80\"}]").0, 200)
    check("the server writes U+FFFD for it", web.take().map { plain([$0["seq"], $0["key"]].map { $0 ?? "-" }) }, ["[2,\"\u{fffd}\"]", "[3,\"🦀\"]"])
    testServerWithoutLog()

    let config = WKWebViewConfiguration(); config.websiteDataStore = .nonPersistent(); config.preferences.inactiveSchedulingPolicy = .none
    let page = WKWebView(frame: NSRect(x: 0, y: 0, width: 1000, height: 2200), configuration: config)
    func js(_ code: String) -> String { script(page, code) }
    page.load(URLRequest(url: URL(string: base + "?app=Unit%20web&delay=0.05")!))
    var start: [[String: Any]] = []
    wait(20) { start += web.take(); return start.filter { $0["event"] as? String == "places" }.count >= 3 }
    check("the page and both frames are ready", Set(start.filter { $0["event"] as? String == "ready" }.map { $0["frame"] as? String ?? "top" }), ["top", "frame", "cross"])
    check("each line has the app", Set(start.compactMap { $0["app"] as? String }), ["Unit web"])
    let places = start.first { $0["event"] as? String == "places" && $0["frame"] == nil }?["controls"] as? [String: Any] ?? [:]
    check("places are known, also inside the shadow root", ["donate", "shadow-donate", "canvas", "knob"].map { places[$0] != nil }, [true, true, true, true])
    check("a hidden control has no place", places["reveal"] == nil && places["context-menu"] == nil, true)

    func act(_ code: String) -> [String] { let r = js(code); check("script", r, "null"); wait(0.12) { false }; return brief(web.take()) }
    _ = act("return null")
    check("press", act("document.getElementById('donate').click(); return null"), ["press donate"])
    check("disabled", act("document.getElementById('disabled').click(); return null"), [])
    check("shadow press", act("document.getElementById('card').shadowRoot.getElementById('shadow-donate').click(); return null"), ["press shadow-donate"])
    check("late button", act("document.getElementById('show-later').click(); return null"), ["press show-later", "appear late"])
    check("a silent write is a change without an input", act("document.getElementById('full-name').value = 'Ada'; return null"), ["change full-name Ada"])
    let type = "const set = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set; const type = (id, v) => { const n = document.getElementById(id); set.call(n, v); n.dispatchEvent(new Event('input', { bubbles: true })); }; "
    check("an input", act(type + "type('email', 'a@b.c'); return null"), ["change email a@b.c", "input email a@b.c"])
    check("a commit", act("document.getElementById('email').dispatchEvent(new Event('change', { bubbles: true })); return null"), ["commit email a@b.c"])
    check("a controlled input takes a real input", act(type + "type('controlled-name', 'Ada'); return null"), ["change controlled-name Ada", "input controlled-name Ada", "state controlled-name Ada"])
    // What React does with a plain write: the screen shows it, the state does not have it.
    check("a controlled input ignores a direct write", act("const n = document.getElementById('controlled-name'); n.value = 'Eve'; n.dispatchEvent(new Event('input', { bubbles: true })); return null"),
          ["change controlled-name Eve", "input controlled-name Eve"])
    check("the state stays", js("return document.getElementById('controlled-name-state').textContent"), "State: Ada")
    check("a controlled input that changes the text", act(type + "type('controlled-code', 'ab-12345'); return null"),
          ["change controlled-code ab-12345", "input controlled-code ab-12345", "state controlled-code AB-123", "change controlled-code AB-123"])
    check("checkbox", act("document.getElementById('refrigerated').click(); return null").contains("commit refrigerated true"), true)
    check("radio", act("document.getElementById('type-o').click(); return null").contains("change blood-type O"), true)
    check("custom dropdown", act("document.getElementById('city').click(); document.getElementById('city-cairo').click(); return null"), ["press city", "press city-cairo", "change city Cairo"])
    check("contenteditable", act("document.getElementById('story').textContent = 'Once 🩸'; return null"), ["change story Once 🩸"])
    check("nested scroll", act("document.getElementById('inner').scrollTo(30, 40); return null"), ["scroll inner [30,40]"])
    // A control that a scroll area cuts in half has only its visible half in "places".
    _ = js("const c = document.getElementById('corner'), i = document.getElementById('inner'); i.scrollTo(700 + c.offsetWidth / 2 - i.clientWidth, 9999); return null")
    var cut: [String: Any]?
    wait { cut = web.take().last { $0["event"] as? String == "places" && $0["frame"] == nil }?["controls"] as? [String: Any] ?? cut; return cut != nil }
    let half = js("""
        const c = document.getElementById('corner'), i = document.getElementById('inner'), r = i.getBoundingClientRect(), w = c.offsetWidth / 2;
        return [r.left + 1 + i.clientWidth - w + (outerWidth - innerWidth) / 2, c.getBoundingClientRect().top + outerHeight - innerHeight, w, c.offsetHeight].map(round)
        """)
    check("the visible half of a control", cut?["corner"].map(plain), half)
    check("a control that is scrolled away has no place", cut?["outer-end"] == nil, true)
    check("knob by key", act("document.getElementById('knob').dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowRight', bubbles: true })); return null"), ["change knob 10"])
    check("drop", act("""
        const d = new DataTransfer(), li = document.getElementById('bag-b'), to = document.getElementById('fridge'), r = to.getBoundingClientRect();
        li.dispatchEvent(new DragEvent('dragstart', { dataTransfer: d, bubbles: true }));
        to.dispatchEvent(new DragEvent('drop', { dataTransfer: d, bubbles: true, cancelable: true, clientY: r.top + 1 }));
        return null
        """), ["drag_start shelf [\"Bag B\"]", "change shelf [\"Bag A\",\"Bag C\",\"Bag D\",\"Bag E\"]", "change fridge [\"Bag B\",\"Bag Z\"]", "drop fridge Bag B"])
    _ = js("document.getElementById('canvas').dispatchEvent(new MouseEvent('mousedown', { button: 2, buttons: 2, detail: 1, screenX: 300, screenY: 200, metaKey: true, bubbles: true })); return null")
    let down = web.take().filter { $0["control"] as? String == "canvas" }
    check("canvas gets it after the raw line", down.map { "\($0["kind"]!) \($0["event"]!) \($0["control"]!)" }, ["input mouse_down canvas", "control down canvas"])
    check("native button numbers", down.map { plain([$0["button"], $0["buttons"], $0["modifiers"], $0["trusted"]].map { $0 ?? "-" }) }, Array(repeating: "[1,[1],[\"command\"],false]", count: 2))
    check("the place in the window", js("return screenX + (\(plain(down.first?["x"] ?? "-")))"), "300")
    check("the other raw events", js("""
        const at = (e) => document.getElementById('canvas').dispatchEvent(e);
        at(new WheelEvent('wheel', { deltaX: 3, deltaY: 40, bubbles: true, cancelable: true })); at(new KeyboardEvent('keydown', { key: 'a', code: 'KeyA', bubbles: true }));
        at(new MouseEvent('mousemove', { buttons: 1, bubbles: true })); at(new MouseEvent('contextmenu', { bubbles: true, cancelable: true })); dispatchEvent(new Event('resize')); return null
        """), "null")
    let others = web.take()
    check("their lines", others.map { "\($0["kind"]!) \($0["event"]!)" }, ["input scroll", "control scroll", "input key_down", "control key_down", "input mouse_drag", "control move", "input context_menu", "window resize"])
    check("a wheel down is a negative dy", others.prefix(2).map { plain([$0["dx"], $0["dy"], $0["unit"]].map { $0 ?? "-" }) }, ["[-3,-40,\"pixel\"]", "[-3,-40,\"-\"]"])
    _ = js("document.getElementById('hang-seconds').value = 0.05; document.getElementById('hang').click(); return null")
    check("hang", web.take().compactMap { $0["event"] as? String }.filter { !["change", "places"].contains($0) }, ["press", "hang", "hang_end"])

    if let pictures {
        var done = false
        page.takeSnapshot(with: nil) { image, _ in
            if let t = image?.tiffRepresentation, let r = NSBitmapImageRep(data: t) { try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: pictures + "/web.png")) }
            done = true
        }
        wait { done }
    }

    // README.md lists every control of the page.
    let readControls = """
        const name = (n) => n.getAttribute('aria-label') || n.title || (n.labels?.length ? [...n.labels[0].childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent.trim()).join('') : '')
          || (n.tagName === 'FIELDSET' ? n.querySelector('legend').textContent : '') || (['INPUT', 'SELECT', 'TEXTAREA'].includes(n.tagName) || n.shadowRoot ? '' : n.textContent.trim());
        const skip = ['status', 'frame-body', 'end', 'labels', 'late-place', 'track', 'card'];
        return everywhere().filter((n) => !skip.includes(n.id) && !/-state$/.test(n.id))
          .map((n) => [n.id, (n.getRootNode().host ?? n).closest('section')?.dataset.page ?? frame, n.tagName.toLowerCase(), n.id === 'city' ? 'City' : name(n)].join(' | ')).join('\\n')
        """
    var real = js(readControls).split(separator: "\n").map(String.init)
    // The frames and the extra window hold one small page.
    for which in ["frame", "cross", "window"] {
        _ = web.take(); page.load(URLRequest(url: URL(string: base + "frame.html?frame=\(which)")!))
        var ready = false; wait(20) { ready = web.take().contains { $0["event"] as? String == "places" && $0["frame"] as? String == which }; return ready }
        check("the page of \(which)", ready, true)
        real += js(readControls).split(separator: "\n").map(String.init)
    }
    let part = ((try? String(contentsOfFile: appsDir + "/README.md", encoding: .utf8)) ?? "").components(separatedBy: "<!-- web controls -->")
    let listed = part.count == 3 ? part[1].split(separator: "\n").filter { $0.hasPrefix("| `") }.map { $0.dropFirst(2).dropLast(2).replacingOccurrences(of: "`", with: "").trimmingCharacters(in: .whitespaces) } : []
    check("README lists the web controls", Set(real).subtracting(listed).sorted(), []); check("README has no other web controls", Set(listed).subtracting(real).sorted(), [])
    if ProcessInfo.processInfo.environment["PRINT_CONTROLS"] != nil { for r in real { let c = r.components(separatedBy: " | "); print("| `\(c[0])` | \(c[1...].joined(separator: " | ")) |") } }

    // One section alone
    page.load(URLRequest(url: URL(string: base + "?page=canvas,frames")!))
    var one: [[String: Any]] = []; wait(20) { one += web.take(); return one.contains { $0["event"] as? String == "places" && $0["frame"] == nil } }
    check("the page flag", js("return [...document.querySelectorAll('section')].map((s) => s.dataset.page).join()"), "canvas,frames")
    testWebKit(base, web)
}
