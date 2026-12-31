// The dialogs page: a sheet, an alert, the open and save panels, a popover and a second window. The welcome page: a window of a first start.
import AppKit

extension Stage: NSPopoverDelegate {
    func dialogs(_ p: TopView) {
        p.put(press("Open sheet", "open-sheet") { [unowned self] in openSheet() }, 20, 16, 150, 32)
        p.put(press("Show alert", "show-alert") { [unowned self] in later { $0.showAlert(attached: false) } }, 20, 56, 150, 32)
        p.put(press("Attached alert", "attached-alert") { [unowned self] in showAlert(attached: true) }, 20, 96, 150, 32)
        p.put(press("Choose file", "choose-file") { [unowned self] in openPanel() }, 190, 16, 150, 32)
        p.put(press("Save file", "save-file") { [unowned self] in savePanel() }, 190, 56, 150, 32)
        p.put(press("Second window", "second-window") { [unowned self] in openSecond() }, 360, 16, 150, 32)
        let b = press("Show popover", "show-popover")
        kit.onAction(b, "press") { [unowned self, unowned b] in openPopover(b) }
        p.put(b, 360, 56, 150, 32)
    }

    func welcome(_ p: TopView) {
        p.text("Name", 20, 16)
        let f = p.put(NSTextField(string: ""), 20, 40, 240, 24)
        kit.name(f, "welcome-name", "Name"); f.delegate = self
        kit.watch(f) { [unowned f] in f.currentEditor()?.string ?? f.stringValue }
        p.put(press("Show welcome", "show-welcome") { [unowned self] in later { $0.showFirst("Welcome to \($0.set.title)") } }, 20, 80, 150, 32)
        p.put(press("Ask", "show-question") { [unowned self] in later { $0.showFirst("Keep this bag?") } }, 190, 80, 150, 32)
        p.put(press("Show tip", "show-tip") { [unowned self] in later { $0.showFirst("Tip of the Day", button: false) } }, 360, 80, 150, 32)
    }

    /// A window that keeps the keyboard of the whole app until Escape closes it, or its close button when it has one.
    func showFirst(_ title: String, button: Bool = true) {
        let w = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 300, height: 90), styleMask: button ? [.titled, .closable] : [.titled], backing: .buffered, defer: false)
        w.title = title; w.isReleasedWhenClosed = false
        let closed = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: nil) { _ in NSApp.stopModal() }
        defer { NotificationCenter.default.removeObserver(closed) }
        let v = TopView(frame: NSRect(x: 0, y: 0, width: 300, height: 90)); w.contentView = v
        let shut = v.put(press("Later", "welcome-later") { NSApp.stopModal() }, 100, 30, 100, 32); shut.keyEquivalent = "\u{1b}"
        w.setFrameOrigin(NSPoint(x: donor.window.frame.midX, y: donor.window.frame.midY))
        WindowNotes.shared.note("open", w)
        NSApp.runModal(for: w); w.orderOut(nil); kit.forget(v)
        answer("show-welcome", title)
    }

    /// A press through accessibility gets its answer only after the action ends. An alert that keeps the thread
    /// would hold that answer, so it opens in the next turn of the run loop.
    private func later(_ run: @escaping (Stage) -> Void) { DispatchQueue.main.async { [weak self] in if let self { run(self) } } }

    private func answer(_ id: String, _ value: Any?, _ more: Fields = Fields()) { kit.control("answer", id, donor.window, value, more) }

    func openSheet() {
        guard donor.window.attachedSheet == nil else { return }
        let sheet = makeSheet()
        donor.window.beginSheet(sheet) { [unowned self] r in
            answer("open-sheet", r == .OK ? "OK" : "Cancel", Fields([("text", kit.value("sheet-name"))]))
            if let v = sheet.contentView { kit.forget(v) }
        }
        WindowNotes.shared.opened(sheet); kit.notePlaces(sheet)
    }

    func makeSheet() -> NSWindow {
        let sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 320, height: 130), styleMask: [.titled], backing: .buffered, defer: true)
        sheet.title = "Sheet"; sheet.isReleasedWhenClosed = false
        let v = TopView(frame: NSRect(x: 0, y: 0, width: 320, height: 130)); sheet.contentView = v
        v.text("Name on the bag", 20, 16)
        let f = v.put(NSTextField(string: ""), 20, 40, 280, 24)
        kit.name(f, "sheet-name", "Name on the bag"); f.delegate = self
        kit.watch(f) { [unowned f] in f.currentEditor()?.string ?? f.stringValue }
        func end(_ r: NSApplication.ModalResponse) { sheet.sheetParent?.endSheet(sheet, returnCode: r) }
        let cancel = v.put(press("Cancel", "sheet-cancel") { end(.cancel) }, 110, 84, 90, 32); cancel.keyEquivalent = "\u{1b}"
        let ok = v.put(press("OK", "sheet-ok") { end(.OK) }, 210, 84, 90, 32); ok.keyEquivalent = "\r"
        sheet.initialFirstResponder = f
        return sheet
    }

    func showAlert(attached: Bool) {
        let a = NSAlert()
        a.messageText = "Discard this bag?"; a.informativeText = "You cannot undo this."; a.alertStyle = .warning
        a.addButton(withTitle: "Discard"); a.addButton(withTitle: "Cancel")
        let id = attached ? "attached-alert" : "show-alert"
        let finish = { [unowned self] (r: NSApplication.ModalResponse) in answer(id, r == .alertFirstButtonReturn ? "Discard" : "Cancel") }
        if attached { a.beginSheetModal(for: donor.window, completionHandler: finish); WindowNotes.shared.opened(a.window) }
        else { a.layout(); WindowNotes.shared.note("open", a.window); finish(a.runModal()) }
    }

    func openPanel() {
        let o = NSOpenPanel()
        o.title = "Choose a donor file"; o.allowsMultipleSelection = true; o.canChooseDirectories = true
        o.directoryURL = URL(fileURLWithPath: set.files)
        o.begin { [unowned self] r in answer("choose-file", r == .OK ? "Open" : "Cancel", Fields([("paths", o.urls.map(\.path))])) }
        WindowNotes.shared.note("open", o)
    }

    func savePanel() {
        let s = NSSavePanel()
        s.title = "Save the donor file"; s.nameFieldStringValue = "donor.txt"; s.directoryURL = URL(fileURLWithPath: set.files)
        s.beginSheetModal(for: donor.window) { [unowned self] r in
            var saved = false
            if r == .OK, let url = s.url { saved = (try? "Blood type O\n".write(to: url, atomically: true, encoding: .utf8)) != nil }
            answer("save-file", r == .OK ? "Save" : "Cancel", Fields([("paths", (r == .OK ? s.url?.path : nil).map { [$0] } ?? [String]()), ("saved", saved)]))
        }
        WindowNotes.shared.note("open", s)
    }

    func openSecond() {
        if let w = second { show(w, activate: false); kit.notePlaces(w); return }
        let w = makeSecond(); second = w
        show(w, activate: false); kit.notePlaces(w)
    }

    /// A blue child window that hangs over the lower edge of the main window by 100 points.
    func openCard() {
        let f = donor.window.frame
        let w = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 200, height: 172), styleMask: [.titled], backing: .buffered, defer: false)
        w.title = "\(set.title) card"; w.isReleasedWhenClosed = false; w.becomesKeyOnlyIfNeeded = true; w.backgroundColor = NSColor(srgbRed: 0.125, green: 0.375, blue: 0.75, alpha: 1)
        w.setFrame(NSRect(x: f.minX + 300, y: f.minY - 100, width: 200, height: 200), display: true)
        donor.window.addChildWindow(w, ordered: .above)
    }

    /// The second window has a fixed size, so a tool that resizes it must say that it could not.
    func makeSecond() -> NSWindow {
        let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: true)
        w.title = "\(set.title) second"; w.isReleasedWhenClosed = false; w.isRestorable = false; w.tabbingMode = .disallowed
        w.setFrame(appKitFrame(at: (set.at.0 + 60, set.at.1 + 60), size: (360, 200), screenHeight: screenHeight()), display: false)
        let v = TopView(frame: w.contentLayoutRect); w.contentView = v
        v.put(press("Second donate", "second-donate"), 20, 20, 150, 32)
        let f = v.put(NSTextField(string: ""), 20, 70, 240, 24)
        kit.name(f, "second-name", "Second name"); f.delegate = self
        kit.watch(f) { [unowned f] in f.currentEditor()?.string ?? f.stringValue }; kit.onAction(f)
        return w
    }

    func popoverContent() -> TopView {
        let v = TopView(frame: NSRect(x: 0, y: 0, width: 200, height: 70))
        v.put(press("Inside popover", "inside-popover"), 20, 18, 160, 32)
        return v
    }

    func openPopover(_ from: NSView) {
        guard popover == nil else { popover?.performClose(nil); return }
        let o = NSPopover(), c = NSViewController(), v = popoverContent()
        c.view = v; o.contentViewController = c; o.contentSize = v.frame.size; o.behavior = .semitransient; o.delegate = self
        popover = o
        o.show(relativeTo: from.bounds, of: from, preferredEdge: .maxY)
    }
    func popoverDidShow(_ n: Notification) {
        kit.control("popover", "show-popover", donor.window, true); kit.notePlaces(popover?.contentViewController?.view.window)
    }
    func popoverDidClose(_ n: Notification) { popover = nil; kit.control("popover", "show-popover", donor.window, false) }
}
