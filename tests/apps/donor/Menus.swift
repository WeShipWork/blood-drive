// The menu bar and the context menu of Donor. Each choice writes the full path of the item.
import AppKit

final class Menus: NSObject, NSMenuDelegate, NSMenuItemValidation {
    unowned let donor: Donor
    private(set) var checked = true
    init(_ donor: Donor) { self.donor = donor }

    private func own(_ title: String, _ key: String = "", _ mods: NSEvent.ModifierFlags = .command, enabled: Bool = true) -> NSMenuItem {
        let i = item(title, enabled ? #selector(pick) : nil, key, mods)
        if enabled { i.target = self }
        return i
    }

    func bar() -> NSMenu {
        let bar = NSMenu()
        let cold = own("Keep Cold", "k"); cold.state = .on
        let late = submenu("Recent Bags", []); late.submenu?.delegate = self   // Filled only when it opens.
        let alternate = own("Close All Bags", "w", [.command, .option]); alternate.isAlternate = true
        let pagesMenu = submenu("Page", pages.enumerated().map { i, p in
            let m = item(p.title, #selector(openPage), i < 9 ? String(i + 1) : "", .control); m.target = self; m.representedObject = p.name
            return m
        })
        [
            appMenu("Donor"),
            submenu("File", [own("New Bag", "n"), own("Open…", "o"), own("Save", "s"), own("Save As…", "s", [.command, .shift]), .separator(),
                             own("Close Bag", "w"), alternate]),
            editMenu(),
            submenu("Blood", [
                cold, own("Out of Stock", enabled: false), .separator(),
                submenu("Type", [submenu("A", [own("Positive", "1"), own("Negative", "2")]), submenu("O", [own("Positive"), own("Negative", enabled: false)])]),
                late, .separator(), own("Sync"), own("Sync"),   // Two items with one title: a tool must not guess.
            ]),
            pagesMenu,
            submenu("Window", [item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"), item("Zoom", #selector(NSWindow.performZoom(_:)))]),
            submenu("Help", [own("Donor Help", "?")]),
        ].forEach { bar.addItem($0) }
        each(bar) { $0.delegate = self }
        return bar
    }

    func context() -> NSMenu {
        let m = NSMenu(title: "Context")
        [own("Copy Label"), own("Move to Fridge"), own("Locked", enabled: false), .separator(), submenu("Send To", [own("Clinic"), own("Lab")])].forEach { m.addItem($0) }
        each(m) { $0.delegate = self }
        return m
    }

    private func each(_ m: NSMenu, _ run: (NSMenu) -> Void) { run(m); m.items.compactMap(\.submenu).forEach { each($0, run) } }

    static func path(_ i: NSMenuItem) -> [String] {
        var names = [i.title], menu = i.menu
        while let m = menu, let up = m.supermenu {
            if let holder = up.items.first(where: { $0.submenu === m }) { names.insert(holder.title, at: 0) }
            menu = up
        }
        return names
    }

    @objc func pick(_ i: NSMenuItem) {
        if i.title == "Keep Cold" { checked.toggle(); i.state = checked ? .on : .off }
        note(i, i.title == "Keep Cold" ? checked : nil)
        if i.title == donor.set.crash { kill(getpid(), SIGKILL) }
        if i.title == "Open…" { donor.stage.openPanel() }
        if i.title == "Save As…" { donor.stage.savePanel() }
    }
    @objc private func openPage(_ i: NSMenuItem) { note(i, nil); if let name = i.representedObject as? String { donor.open(name) } }

    private func note(_ i: NSMenuItem, _ value: Any?) {
        // Items with one title differ in their place in the menu. The place counts separators, from 0.
        log.note("menu", "pick", Fields([("path", Menus.path(i)), ("index", i.menu?.index(of: i)), ("value", value)]))
        donor.status.stringValue = "pick \(Menus.path(i).joined(separator: " > "))"
    }

    /// Items such as Copy and Hide belong to AppKit. A notice tells about them after they ran.
    func watchStandardItems() {
        NotificationCenter.default.addObserver(forName: NSMenu.didSendActionNotification, object: nil, queue: nil) { [weak self] n in
            guard let self, let i = n.userInfo?["MenuItem"] as? NSMenuItem, i.target !== self, i.menu?.supermenu != nil else { return }
            note(i, nil)
        }
    }

    func validateMenuItem(_ i: NSMenuItem) -> Bool { true }
    func menuNeedsUpdate(_ m: NSMenu) {
        guard m.title == "Recent Bags", m.items.isEmpty else { return }
        ["Bag 41", "Bag 42"].forEach { m.addItem(own($0)) }
    }
    // Spotlight offers the commands of each app. So once after a start of the Mac it reads every menu of an app in front: AppKit
    // tells the app that each menu opens and closes (`-[NSMenu _simulateOpening:]`), and no menu shows. The framework that asks
    // is in the call stack then. A read through accessibility does not have it: that is the work of a driver, and it stays an `open`.
    private var read = Set<ObjectIdentifier>()
    func menuWillOpen(_ m: NSMenu) {
        if Thread.callStackSymbols.contains(where: { $0.contains("UIIntelligenceSupport") }) {
            read.insert(ObjectIdentifier(m))
            log.note("menu", "read", Fields([("menu", m.title), ("by", "Spotlight")]))
        } else {
            read.remove(ObjectIdentifier(m))   // A read that never told its end must not hide the close of this open.
            log.note("menu", "open", Fields([("menu", m.title)]))
        }
    }
    func menuDidClose(_ m: NSMenu) { if read.remove(ObjectIdentifier(m)) == nil { log.note("menu", "close", Fields([("menu", m.title)])) } }
}
