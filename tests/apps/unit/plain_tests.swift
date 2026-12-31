import AppKit

func testPlain() {
    // JSON
    check("text", json("a\"b\\c\nd\u{1}é🩸\u{2028}"), "\"a\\\"b\\\\c\\nd\\u0001é🩸\\u2028\"")
    check("numbers", [1.0, 0.1, 10.256, -0.5, 100, .nan, -0.001].map { json($0) }, ["1", "0.1", "10.26", "-0.5", "100", "null", "0"])
    check("a true value is not a number", json([true, 1] as [Any]), "[true,1]")
    check("nil fields stay out, Null stays", json(Fields([("a", nil), ("b", Null()), ("c", Fields([("d", [1, 2])]))])), "{\"b\":null,\"c\":{\"d\":[1,2]}}")
    let hard = "Say \"yes\" \\ \u{7f}\u{0}\r\t👩🏽‍⚕️ תרומה"
    check("a real JSON reader gets the same text back", (try? JSONSerialization.jsonObject(with: Data(json([hard]).utf8))) as? [String], [hard])

    // Flags
    let known: Set<String> = ["at", "title", "hang"], on: Set<String> = ["activate"]
    func read(_ a: [String]) throws -> Flags { try Flags(a, values: known, switches: on) }
    let f = try! read(["--at", "-20,30.5", "--title=A = B", "-ApplePersistenceIgnoreState", "YES", "--activate", "-psn_0_1"])
    let at = try! f.pair("at", (0, 0))
    check("a pair", [at.0, at.1], [-20, 30.5])
    check("a value with =", f.text("title", ""), "A = B"); check("a switch", f.has("activate"), true)
    fails("unknown flag", "unknown flag: --page") { _ = try read(["--page", "x"]) }
    fails("no value", "--at needs a value") { _ = try read(["--at"]) }
    fails("loose word", "unexpected word: text") { _ = try read(["text"]) }
    fails("bad pair", "--at must be two numbers with a comma, not 1") { _ = try read(["--at", "1"]).pair("at", (0, 0)) }
    fails("bad number", "--hang must be a number from 0 to 600, not 601") { _ = try read(["--hang", "601"]).number("hang", 5, 0...600) }
    fails("unknown page", "--page must be one of \(pageNames.joined(separator: ", ")), not x") {
        _ = try Settings(Flags(["--page", "x"], values: donorValues, switches: donorSwitches))
    }
    fails("too small", "--size must be from 480,360 to 1100,760") { _ = try Settings(Flags(["--size", "100,100"], values: donorValues, switches: donorSwitches)) }

    // Places
    check("window point", windowPoint(NSPoint(x: 10, y: 270), frameHeight: 300), NSPoint(x: 10, y: 30))
    check("frame", appKitFrame(at: (200, 150), size: (760, 600), screenHeight: 1000), NSRect(x: 200, y: 250, width: 760, height: 600))
    check("modifiers", modifierNames([.command, .shift, .option, .control, .capsLock, .function]), ["command", "shift", "option", "control", "function", "capsLock"])

    // The front window is the first one of layer 0 that is not invisible and not the menu bar.
    let list: [[String: Any]] = [[kCGWindowLayer as String: 25, kCGWindowNumber as String: 1], [kCGWindowLayer as String: 0, kCGWindowAlpha as String: 0.0, kCGWindowNumber as String: 2],
                                 [kCGWindowLayer as String: 0, kCGWindowNumber as String: 4, kCGWindowBounds as String: ["X": 0.0, "Y": 0.0, "Width": 1024.0, "Height": 30.0]],
                                 [kCGWindowLayer as String: 0, kCGWindowNumber as String: 3, kCGWindowOwnerName as String: "Cover", kCGWindowOwnerPID as String: 9,
                                  kCGWindowBounds as String: ["X": 1.0, "Y": 2.0, "Width": 3.0, "Height": 4.5]]]
    check("front window", topWindow(list).map { json(windowFields($0)) }, "{\"window_id\":3,\"owner\":\"Cover\",\"pid\":9,\"frame\":[1,2,3,4.5]}")

    // The log survives a deleted file, and every line has the same head.
    log.note("app", "active"); try? FileManager.default.removeItem(atPath: reader.path); log.note("app", "inactive", Fields([("value", 1.5)]))
    let line = reader.take().first ?? [:]
    check("head", Set(line.keys), ["seq", "time_ms", "app", "pid", "active", "kind", "event", "value"])
    check("the number of the line goes on", line["seq"] as? Int, 2)
    check("the time is now", abs((line["time_ms"] as? Double ?? 0) / 1000 - Date().timeIntervalSince1970) < 5, true)
}

/// Events are made in memory and given to the recorder. Nothing is posted.
func testInput() {
    let w = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 300, height: 200), styleMask: [.titled], backing: .buffered, defer: true)
    w.isReleasedWhenClosed = false
    let b = press("Hit", "hit"); b.frame = NSRect(x: 10, y: 20, width: 100, height: 30); w.contentView!.addSubview(b)
    func mouse(_ t: NSEvent.EventType, _ p: NSPoint, _ clicks: Int, _ m: NSEvent.ModifierFlags = []) -> NSEvent {
        NSEvent.mouseEvent(with: t, location: p, modifierFlags: m, timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0, clickCount: clicks, pressure: 1)!
    }
    let down = mouse(.leftMouseDown, NSPoint(x: 5, y: 6), 2, [.command, .shift])
    _ = reader.take()
    Input.shared.handle(down) { b.performClick(nil) }
    let lines = reader.take()
    check("the raw event comes before the press", lines.map { "\($0["kind"]!) \($0["event"]!)" }, ["input mouse_down", "control press"])
    check("raw fields", [lines[0]["clicks"], lines[0]["button"], lines[0]["modifiers"], lines[0]["buttons"]].map { plain($0 ?? "-") }, ["2", "0", "[\"command\",\"shift\"]", "[0]"])
    check("a press by mouse has the clicks", lines[1]["clicks"] as? Int, 2)
    Input.shared.dequeued(down)
    check("one event is written once", reader.take().count, 0)
    Input.shared.dequeued(mouse(.leftMouseUp, .zero, 1))
    check("no button is held after the release", plain(reader.take().first?["buttons"] ?? "-"), "[]")
    b.performClick(nil)
    let quiet = reader.take()
    check("a press without an event has no pointer fields", [quiet.count, quiet[0]["clicks"] == nil && quiet[0]["modifiers"] == nil ? 1 : 0], [1, 1])

    let key = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [.option], timestamp: 0, windowNumber: 0, context: nil, characters: "é", charactersIgnoringModifiers: "e", isARepeat: true, keyCode: 14)!
    Input.shared.handle(key) {}
    let k = reader.take().first ?? [:]
    check("key fields", [k["event"], k["key"], k["key_plain"], k["key_code"], k["repeat"], k["modifiers"]].map { plain($0 ?? "-") }, ["key_down", "é", "e", "14", "true", "[\"option\"]"])
    // A driver that types an emoji one UTF-16 unit at a time makes two keys with half an emoji each.
    let half = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true)!
    half.keyboardSetUnicodeString(stringLength: 1, unicodeString: [0xd83e])
    Input.shared.handle(NSEvent(cgEvent: half)!) {}
    check("half of an emoji", reader.take().first?["key"] as? String, "\u{fffd}")
    check("a key has no place", k["x"] == nil && k["screen_x"] == nil, true)

    if let wheel = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: -30, wheel2: 7, wheel3: 0).flatMap(NSEvent.init(cgEvent:)) {
        Input.shared.handle(wheel) {}
        let s = reader.take().first ?? [:]
        check("scroll fields", [s["event"], s["dx"], s["dy"], s["precise"]].map { plain($0 ?? "-") }, ["scroll", "7", "-30", "true"])
        check("this program made the event", s["source_pid"] as? Int, Int(getpid()))
    } else { check("a scroll event", false, true) }
}
