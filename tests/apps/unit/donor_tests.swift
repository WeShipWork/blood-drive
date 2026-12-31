import AppKit
import WebKit

/// Every native control: "page id" to the role and the name that accessibility gives.
var catalog: [String: (page: String, role: String, name: String)] = [:]

func every(_ v: NSView) -> [NSView] { [v] + v.subviews.flatMap(every) }
func find<V: NSView>(_ root: NSView, _ id: String, _ type: V.Type = V.self) -> V {
    guard let v = every(root).first(where: { $0.accessibilityIdentifier() == id }) as? V else { fatalError("no control \(id)") }
    return v
}

/// What accessibility shows for a view. For most controls that is the cell, not the view.
func element(_ v: NSView) -> NSAccessibilityProtocol {
    if v.accessibilityRole() == .unknown, let c = (v as? NSControl)?.cell { return c }
    return v
}

func collect(_ page: String, _ root: NSView) {
    for v in every(root) where Kit.shared.owns(v) {
        let e = element(v), id = v.accessibilityIdentifier()
        check("accessibility shows the id \(id)", e.accessibilityIdentifier() ?? "", id)
        let title = (v as? NSButton).map { $0 is NSPopUpButton ? "" : $0.title } ?? ""
        if title.isEmpty { check("accessibility shows the name of \(id)", e.accessibilityLabel(), v.accessibilityLabel()) }
        else if !title.isEmpty { check("accessibility shows the title of \(id)", e.accessibilityTitle(), title) }
        catalog[id] = (page, e.accessibilityRole()?.rawValue ?? "?", !title.isEmpty ? title : e.accessibilityLabel() ?? "")
    }
}

/// The names of all fields and events that a log line had in these tests. README.md must explain each one.
var seenInLog: Set<String> = []

func picture(_ v: NSView, _ name: String) {
    guard let pictures, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
    v.cacheDisplay(in: v.bounds, to: rep)
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(pictures)/\(name).png"))
}

func testPages() {
    for count in [1, 99, 100, 101, 250] {
        var few = Settings(); few.count = count; few.page = "big"
        let d = Donor(few); d.makeWindow()
        check("big page of \(count)", every(d.page!).filter { $0.accessibilityIdentifier().hasPrefix("item-") || $0.accessibilityIdentifier().hasPrefix("group-") }.count, count)
    }
    var set = Settings(); set.files = work
    set.hang = 0.05; set.delay = 0.05
    let donor = Donor(set)
    donor.makeWindow()
    let w = donor.window!, root = w.contentView!
    app.mainMenu = donor.menus.bar()
    _ = reader.take()

    for name in pageNames {
        donor.open(name)
        root.layoutSubtreeIfNeeded()
        collect(name, donor.page!)
        check("page \(name) is alone", root.subviews.count, 2)
        picture(root, "donor-\(name)")
        if name == "big" {
            let all = every(donor.page!).filter { ($0.accessibilityIdentifier()).hasPrefix("item-") || $0.accessibilityIdentifier().hasPrefix("group-") }
            check("the big page has 5,000 elements", all.count, 5000)
            check("each has its own id", Set(all.map { $0.accessibilityIdentifier() }).count, 5000)
        }
    }
    _ = reader.take()

    // Buttons
    donor.open("buttons"); _ = reader.take()
    find(root, "donate", NSButton.self).performClick(nil)
    check("press", reader.short(), ["press donate"]); check("the status line shows it", donor.status.stringValue, "press donate")
    find(root, "disabled", NSButton.self).performClick(nil); check("a disabled button does nothing", reader.short(), [])
    find(root, "pin", NSButton.self).performClick(nil); check("a toggle has a value", reader.short(), ["change pin true", "press pin true"])
    find(root, "save-2", NSButton.self).performClick(nil); check("the second Save", reader.short(), ["press save-2"])
    let hover = find(root, "hover-box", HoverBox.self), reveal = find(root, "reveal", NSButton.self)
    check("hidden at first", reveal.isHidden, true)
    _ = hover.accessibilityPerformShowAlternateUI(); check("accessibility reveals it", [reveal.isHidden, false], [false, false])
    _ = hover.accessibilityPerformShowDefaultUI(); check("and hides it", reveal.isHidden, true)
    check("hover lines", reader.short(), ["show_alternate hover-box true", "show_default hover-box false"])
    _ = element(find(root, "unit-7", NSButton.self)).accessibilityCustomActions()?.first?.handler?(); check("custom action", reader.short(), ["custom_action unit-7 Discard"])
    find(root, "hang", NSButton.self).performClick(nil)
    check("hang", reader.take().compactMap { $0["event"] as? String }, ["press", "hang", "hang_end"])
    find(root, "show-later", NSButton.self).performClick(nil); wait { every(root).contains { $0.accessibilityIdentifier() == "late" } }
    check("the late button", reader.short(), ["press show-later", "appear late"])
    collect("buttons", donor.page!)
    let list = find(root, "button-list", NSScrollView.self)
    check("Far below starts outside the visible part", visiblePart(find(root, "far-below", NSButton.self)) == nil, true)
    let places = json(Kit.shared.places(root))
    check("places: only what a person can see", ["donate", "near", "late", "far-below", "outside", "reveal"].map { places.contains("\"\($0)\":[") }, [true, true, true, false, false, false])
    check("a place counts from the corner of the window", places.contains("\"donate\":[20,\(json(w.frame.height - w.contentLayoutRect.height + 16)),120,32]"), true)
    list.contentView.scroll(to: NSPoint(x: 0, y: 790)); list.reflectScrolledClipView(list.contentView)
    check("scroll is written", reader.short(), ["scroll button-list [0,790]"])
    check("Outside is left of the window", find(root, "outside", NSButton.self).convert(NSRect(x: 0, y: 0, width: 120, height: 32), to: nil).maxX < 0, true)

    // Text
    donor.open("text"); _ = reader.take()
    let name = find(root, "full-name", NSTextField.self)
    name.stringValue = "Ada"; Kit.shared.look()
    check("a silent write is a change without an action", reader.short(), ["change full-name Ada"])
    let unit = find(root, "unit-number", NSTextField.self), saved = find(root, "saved-unit", NSTextField.self)
    unit.stringValue = "B-7"; Kit.shared.look()
    check("the app does not have the value yet", saved.stringValue, "Saved unit: A-100")
    NotificationCenter.default.post(name: NSControl.textDidEndEditingNotification, object: unit, userInfo: ["NSTextMovement": NSTextMovement.tab.rawValue])
    check("the end of the edit commits", saved.stringValue, "Saved unit: B-7")
    let commit = reader.take()
    check("commit lines", brief(commit), ["change unit-number B-7", "commit unit-number B-7", "change saved-unit Saved unit: B-7"])
    check("the reason", commit.first { $0["event"] as? String == "commit" }?["reason"] as? String, "tab")
    let notes = find(root, "notes", NSTextView.self)
    notes.insertText("Line 1\n🩸", replacementRange: NSRange(location: 0, length: 0))
    check("notes", reader.short(), ["change notes Line 1\n🩸", "commit notes Line 1\n🩸"])
    find(root, "passcode", NSTextField.self).stringValue = "s3cret"; Kit.shared.look()
    check("the log shows the passcode, because a test must compare it", reader.short(), ["change passcode s3cret"])

    // Choices
    donor.open("choices"); _ = reader.take()
    find(root, "refrigerated", NSButton.self).performClick(nil); check("checkbox", reader.short(), ["change refrigerated true", "action refrigerated true"])
    find(root, "type-b", NSButton.self).performClick(nil); check("radio", reader.short(), ["change blood-type Type B", "action blood-type Type B"])
    check("only one radio is on", ["type-a", "type-b", "type-o"].map { find(root, $0, NSButton.self).state == .on }, [false, true, false])
    let rh = find(root, "rh-factor", NSPopUpButton.self)
    rh.menu!.performActionForItem(at: 1); check("popup", reader.short().filter { !$0.hasPrefix("focus") }, ["change rh-factor Negative", "action rh-factor Negative"])
    check("the last choice is off", rh.item(withTitle: "Unknown")?.isEnabled, false)
    let volume = find(root, "volume", NSSlider.self)
    volume.doubleValue = 300; volume.sendAction(volume.action, to: volume.target); check("slider", reader.short(), ["change volume 300", "action volume 300"])
    volume.sendAction(volume.action, to: volume.target); check("an action without a new value", reader.short(), ["action volume 300"])
    let bags = find(root, "bags", NSStepper.self)
    bags.integerValue = 3; bags.sendAction(bags.action, to: bags.target); check("stepper", reader.short(), ["change bags 3", "action bags 3"])
    check("the label follows", find(root, "bags-shown", NSTextField.self).stringValue, "3")
    let size = find(root, "bag-size", NSSegmentedControl.self)
    size.selectedSegment = 2; Kit.shared.look(); check("segments", reader.short(), ["change bag-size Large"])
    let date = find(root, "donation-date", NSDatePicker.self)
    date.dateValue = Date(timeIntervalSince1970: 1_768_435_200 + 86400); Kit.shared.look(); check("date", reader.short(), ["change donation-date 2026-01-16"])

    // Tabs, labels, canvas
    donor.open("tabs"); _ = reader.take()
    find(root, "tabs", NSTabView.self).selectTabViewItem(at: 1); check("tab", reader.short(), ["change tabs Second"])
    for i in 0..<3 { find(root, "tabs", NSTabView.self).selectTabViewItem(at: i); collect("tabs", donor.page!) }
    donor.open("labels")
    check("labels are kept as written", labelTitles.map { find(root, $0.0, NSButton.self).title }, labelTitles.map(\.1))
    donor.open("canvas"); _ = reader.take()
    check("first click", [find(root, "canvas", Canvas.self), find(root, "strict-canvas", Canvas.self)].map { $0.acceptsFirstMouse(for: nil) }, [true, false])
    let canvas = find(root, "canvas", Canvas.self), at = canvas.convert(NSPoint(x: 30, y: 40), to: nil)
    let click = NSEvent.mouseEvent(with: .rightMouseDown, location: at, modifierFlags: [.control], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
    canvas.rightMouseDown(with: click)
    let hit = reader.take().first ?? [:]
    check("canvas place", [hit["event"], hit["local_x"], hit["local_y"]].map { plain($0 ?? "-") }, ["down", "30", "40"])

    // Dialogs: the windows are built but not shown.
    donor.open("dialogs")
    let sheet = donor.stage.makeSheet(), second = donor.stage.makeSecond()
    collect("dialogs", sheet.contentView!); collect("dialogs", second.contentView!); picture(sheet.contentView!, "donor-sheet"); picture(second.contentView!, "donor-second")
    collect("dialogs", donor.stage.popoverContent())
    collect("letter", donor.stage.makeInks().contentView!)
    check("the pictures show the light look, also on a dark desktop", sheet.effectiveAppearance.name, .aqua)
    check("the second window has a fixed size", second.styleMask.contains(.resizable), false)
    check("the main window has limits", [w.minSize, w.maxSize], [smallest, largest])
    let status = NSView(); status.addSubview(donor.status); collect("every page", status)

    // Menus
    let bar = app.mainMenu!
    func menu(_ path: String...) -> NSMenuItem {
        var items = bar.items, found: NSMenuItem!
        for p in path { found = items.first { $0.title == p }; items = found.submenu?.items ?? [] }
        return found
    }
    func choose(_ i: NSMenuItem) { i.menu!.performActionForItem(at: i.menu!.index(of: i)) }
    _ = reader.take()
    choose(menu("Blood", "Type", "A", "Negative"))
    choose(menu("Blood", "Keep Cold"))
    let sync = menu("Blood").submenu!; sync.performActionForItem(at: sync.items.count - 1)
    let picks = reader.take().filter { $0["event"] as? String == "pick" }
    check("menu paths", picks.map { plain($0["path"] ?? "-") }, ["[\"Blood\",\"Type\",\"A\",\"Negative\"]", "[\"Blood\",\"Keep Cold\"]", "[\"Blood\",\"Sync\"]"])
    check("a checked item turns off", [picks[1]["value"] as? Bool, menu("Blood", "Keep Cold").state == .on], [false, false])
    check("the place tells two equal titles apart", picks[2]["index"] as? Int, sync.items.count - 1)
    sync.update()
    check("a disabled item", menu("Blood", "Out of Stock").isEnabled, false)
    menu("Blood", "Recent Bags").submenu!.delegate!.menuNeedsUpdate!(menu("Blood", "Recent Bags").submenu!)
    check("a menu that fills late", menu("Blood", "Recent Bags").submenu!.items.map(\.title), ["Bag 41", "Bag 42"])
    choose(menu("Page", "Outline")); check("a page from the menu", donor.pageName, "outline")
}

/// Turns the run loop until something is true, for at most five seconds.
func wait(_ seconds: Double = 5, _ done: () -> Bool) {
    let end = Date().addingTimeInterval(seconds)
    while !done(), Date() < end { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02)) }
}

func testLists() {
    let t = DonorTable()
    check("500 rows", [t.rows.count, t.table.numberOfRows], [500, 500])
    check("the names", [t.rows[0].name, t.rows[499].name], ["Donor 001", "Donor 500"])
    _ = reader.take()
    t.rename(row: 2, to: "Ada", reason: "return"); check("rename", [t.rows[2].name] + reader.short(), ["Ada", "rename donors Ada"])
    t.rename(row: 2, to: "Ada", reason: "other"); check("an edit without a change", reader.short(), ["commit donors Ada"])
    t.rename(row: -1, to: "x", reason: "other"); check("no such row", reader.short(), [])
    t.table.selectRowIndexes([1, 3], byExtendingSelection: false); check("select", reader.short(), ["change donors [1,3]"])
    t.table.sortDescriptors = [NSSortDescriptor(key: "name", ascending: false)]
    check("sort", [t.rows[0].name, t.rows[498].name], ["Donor 500", "Donor 001"]); Kit.shared.look(); _ = reader.take()

    let s = Storage()
    s.outline.expandItem(s.rooms[1]); s.outline.expandItem(s.rooms[1].children[0]); s.outline.collapseItem(s.rooms[1])
    check("outline", reader.short(), ["expand storage Room 2", "expand storage Shelf 2.1", "collapse storage Shelf 2.1", "collapse storage Room 2"])
    s.outline.selectRowIndexes([2], byExtendingSelection: false); check("outline select", reader.short(), ["change storage Room 3"])

    let a = DragList("shelf", "Shelf", ["A", "B", "C"]), b = DragList("fridge", "Fridge", ["Z"])
    for l in [a, b] { l.all = { [a, b] } }
    check("move to the other list", [b.move("B", to: 0)].description + "\(a.items)\(b.items)", "[true][\"A\", \"C\"][\"B\", \"Z\"]")
    check("the drop lines", reader.short(), ["change shelf [\"A\",\"C\"]", "change fridge [\"B\",\"Z\"]", "drop fridge B"])
    _ = a.move("A", to: 2); check("move down in one list", a.items, ["C", "A"])
    _ = a.move("A", to: 0); check("move up in one list", a.items, ["A", "C"])
    check("an unknown item", a.move("Q", to: 0), false); _ = reader.take()

    let drop = FileDrop(frame: .zero), board = NSPasteboard(name: .init("blood-drive-unit"))
    board.clearContents(); board.writeObjects([URL(fileURLWithPath: work + "/a file.txt") as NSURL])
    check("file drop", drop.take(board), true); check("file drop line", reader.short(), ["drop file-drop [\"\(work)/a file.txt\"]"])
    board.clearContents(); board.setString("no file", forType: .string); check("text is not a file", drop.take(board), false)
    board.releaseGlobally()
}

func testCover() {
    let c = Cover(title: "Cover", at: (180, 130), size: (800, 640), quiet: true)
    c.makeWindow(); _ = reader.take()
    c.typed.insertText("typing", replacementRange: NSRange(location: 0, length: 0)); check("cover text", reader.short(), ["change cover-text typing"])
    collect("Cover", c.window.contentView!)
    func desk(_ pid: Int, _ window: Int, _ x: CGFloat) -> Desk {
        Desk(app: Fields([("name", "App \(pid)"), ("pid", pid)]), appPid: pid, top: [kCGWindowNumber as String: window], pointer: CGPoint(x: x, y: 5))
    }
    func events() -> [String] { reader.take().compactMap { $0["event"] as? String } }
    c.look(desk(1, 10, 0)); check("the start values", events(), ["front_app", "front_window", "pointer"])
    c.look(desk(1, 10, 0)); check("no change, no line", events(), [])
    c.look(desk(1, 11, 0)); check("a new front window", events(), ["front_window"])
    c.look(desk(2, 11, 3)); check("a new app and a moved pointer", events(), ["front_app", "pointer"])
}

/// README.md lists every control. This keeps the list true.
func testReadme() {
    var real: [String: String] = [:]
    for (id, c) in catalog where !(c.page == "big" && id != "big") {
        let name = c.name == labelTitles.first { $0.0 == "long" }!.1 ? "(16 times \"Very long label \", then \"end\")" : c.name == "  Spaces  " ? "(two spaces) Spaces (two spaces)" : c.name.replacingOccurrences(of: "\n", with: "⏎")
        real[id] = "\(c.page) | \(c.role) | \(name)"
    }
    if ProcessInfo.processInfo.environment["PRINT_CONTROLS"] != nil { for (id, r) in real.sorted(by: { ($0.value, $0.key) < ($1.value, $1.key) }) { print("| `\(id)` | \(r) |") } }
    let text = (try? String(contentsOfFile: appsDir + "/README.md", encoding: .utf8)) ?? ""
    var listed: [String: String] = [:]
    let part = text.components(separatedBy: "<!-- native controls -->")
    guard part.count == 3 else { check("README has the native list", part.count, 3); return }
    for line in part[1].split(separator: "\n") where line.hasPrefix("| `") {
        let cells = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        listed[cells[0].trimmingCharacters(in: ["`"])] = cells[1...3].joined(separator: " | ")
    }
    for id in Set(real.keys).union(listed.keys).sorted() where real[id].map({ $0.trimmingCharacters(in: .whitespaces) }) != listed[id].map({ $0.trimmingCharacters(in: .whitespaces) }) {
        check("README: \(id)", listed[id] ?? "not in README", real[id] ?? "not in the app")
    }
    passed += 1
}

/// Test authors read the log by its field names, so README.md must explain each field and each event.
/// The names come from the lines that these tests saw, and from the sources for what only a real window can cause.
func testLogNames() {
    let text = (try? String(contentsOfFile: appsDir + "/README.md", encoding: .utf8)) ?? ""
    guard let from = text.range(of: "## The log"), let to = text.range(of: "## Donor\n") else { check("README has the log format", "no", "yes"); return }
    let explained = Set(found("`([a-z_]+)`", String(text[from.lowerBound..<to.lowerBound])))
    var written = seenInLog
    for file in ["shared/Input.swift", "shared/Kit.swift", "shared/Desk.swift", "donor/Donor.swift", "donor/Pages.swift", "donor/Lists.swift", "donor/Canvas.swift",
                 "donor/Dialogs.swift", "donor/Menus.swift", "cover/Cover.swift", "webkit/WebHost.swift"] {
        let code = (try? String(contentsOfFile: "\(appsDir)/\(file)", encoding: .utf8)) ?? ""
        check("\(file) is there", code.isEmpty, false)
        for line in code.split(separator: "\n").map(String.init) where line.contains("Fields(") || line.contains("f.pairs") || line.contains("note(") || line.contains("control(") || line.hasPrefix("        (\"") {
            written.formUnion(found("\\(\"([a-z_]+)\", ", line))
        }
        written.formUnion(found("note\\(\"[a-z]+\", \"([a-z_]+)\"", code))
    }
    for file in ["web/donor.js", "electron/main.js"] {
        let code = (try? String(contentsOfFile: "\(appsDir)/\(file)", encoding: .utf8)) ?? ""
        check("\(file) is there", code.isEmpty, false)
        for call in found("note\\((\"[^;]*)", code) { written.formUnion(found("[{,] ([a-z_]+):", call)); written.formUnion(found("^\"[a-z]+\", \"([a-z_]+)\"", call)) }
    }
    // These two are options of a listener in donor.js.
    check("README explains every name in the log", written.subtracting(["capture", "passive"]).subtracting(explained).sorted(), [])
}
func found(_ pattern: String, _ text: String) -> [String] {
    let r = try! NSRegularExpression(pattern: pattern)
    return r.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { Range($0.range(at: 1), in: text).map { String(text[$0]) } }
}
