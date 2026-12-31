// Donor: the native app that every tool is tested against. README.md lists its flags, controls and log lines.
import AppKit

struct Settings {
    var title = "Donor", page = "buttons"
    var at = (200.0, 150.0), size = (760.0, 600.0)
    var hang = 5.0, delay = 2.0, slow = 0.0, count = 5000
    var files = NSTemporaryDirectory()
    var document = ""
    var activate = false, second = false, palette = false, card = false
    var follow: (Double, Double)?
    var leave = 0.0
    var push = "none", crash = "", tell: [String] = []

    init() {}
    init(_ f: Flags) throws {
        title = f.text("title", title)
        page = try f.choice("page", page, pageNames)
        at = try f.pair("at", at)
        size = try f.pair("size", size)
        guard size.0 >= smallest.width, size.1 >= smallest.height, size.0 <= largest.width, size.1 <= largest.height else {
            throw FlagError(message: "--size must be from \(json(smallest.width)),\(json(smallest.height)) to \(json(largest.width)),\(json(largest.height))")
        }
        hang = try f.number("hang", hang, 0...600)
        delay = try f.number("delay", delay, 0...600)
        slow = try f.number("slow-start", slow, 0...600)
        leave = try f.number("late-leave", leave, 0...600)
        count = Int(try f.number("count", Double(count), 1...20000))
        files = f.text("files", files)
        document = f.text("document", document)
        activate = f.has("activate"); second = f.has("second"); palette = f.has("palette"); card = f.has("card")
        if !f.text("follow", "").isEmpty { follow = try f.pair("follow", (0, 0)) }
        push = try f.choice("push", push, pushes)
        crash = f.text("crash", "")
        tell = f.text("tell", "").split(separator: ",").map(String.init)
    }
}

let donorValues: Set<String> = commonValues.union(["follow", "page", "hang", "delay", "slow-start", "count", "files", "document", "push", "crash", "tell", "late-leave"])
let donorSwitches: Set<String> = ["activate", "second", "palette", "card"]
/// The limits of the main window. They count the whole frame, title bar included.
let smallest = NSSize(width: 480, height: 360), largest = NSSize(width: 1100, height: 760)

/// A view that counts from the top, so a page reads like a screen.
class TopView: NSView {
    override var isFlipped: Bool { true }
    @discardableResult
    func put<V: NSView>(_ v: V, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> V {
        v.frame = NSRect(x: x, y: y, width: w, height: h); addSubview(v); return v
    }
    @discardableResult
    func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat = 200) -> NSTextField { put(NSTextField(labelWithString: s), x, y, w, 18) }
}

/// A status line that shows the last control event, so a picture of the window shows it too.
let statusHeight: CGFloat = 26

final class Donor: NSObject, NSApplicationDelegate {
    let set: Settings
    var window: NSWindow!
    let status = NSTextField(labelWithString: "Ready")
    private(set) var page: TopView?
    private(set) var pageName = ""
    lazy var stage = Stage(self)
    lazy var menus = Menus(self)

    init(_ set: Settings) { self.set = set }

    /// macOS calls the start finished before `applicationDidFinishLaunching`, so a slow start happens here.
    func applicationWillFinishLaunching(_ n: Notification) { if set.slow > 0 { start() } }
    func applicationDidFinishLaunching(_ n: Notification) { if set.slow == 0 { start() } }

    func start() {
        NSApp.mainMenu = menus.bar()
        menus.watchStandardItems()
        WindowNotes.shared.start(); Kit.shared.start(); watchPlaces()
        makeWindow()
        show(window, activate: set.activate)
        if set.second { stage.openSecond() }
        if set.card { stage.openCard() }
        followDisplays()
        noteEnvironment(); pushLater()
        if set.slow > 0 { CATransaction.flush() }  // brings the window to the screen without a turn of the run loop
        log.note("app", "ready", Fields([("page", pageName), ("window", window.title), ("window_id", windowID(window)), ("frame", frameList(window))]))
        if set.slow > 0 { Thread.sleep(forTimeInterval: set.slow) }
    }

    func makeWindow() {
        let leaving = LeavingWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: true)
        leaving.wait = set.leave; leaving.takesKeys = !set.palette; window = leaving
        window.title = set.title
        if !set.document.isEmpty { window.representedURL = URL(fileURLWithPath: set.document) }
        window.isReleasedWhenClosed = false; window.isRestorable = false; window.tabbingMode = .disallowed
        window.minSize = smallest; window.maxSize = largest
        window.acceptsMouseMovedEvents = true
        window.setFrame(appKitFrame(at: set.at, size: set.size, screenHeight: screenHeight()), display: false)
        let content = TopView(frame: window.contentLayoutRect)
        window.contentView = content
        Kit.shared.name(status, "status")
        content.put(status, 12, content.bounds.height - statusHeight + 4, content.bounds.width - 24, 18)
        status.autoresizingMask = [.width, .minYMargin]
        status.lineBreakMode = .byTruncatingTail
        Kit.shared.afterControl = { [status] event, id, value in
            status.stringValue = value.map { "\(event) \(id) \(json($0))" } ?? "\(event) \(id)"
        }
        open(set.page)
    }

    func open(_ name: String) {
        guard let content = window.contentView, let build = pages.first(where: { $0.name == name })?.build else { return }
        if let old = page { window.makeFirstResponder(nil); Kit.shared.forget(old); old.removeFromSuperview() }
        let area = NSRect(x: 0, y: 0, width: content.bounds.width, height: content.bounds.height - statusHeight)
        let new = TopView(frame: area)
        new.autoresizingMask = [.width, .height]
        content.addSubview(new)
        page = new; pageName = name
        build(stage, new)
        status.stringValue = "Ready"
        log.note("app", "page", Fields([("page", name)]))
        Kit.shared.notePlaces(window)
    }

    /// The places change when a window opens, changes its size or gets a new tab.
    func watchPlaces() {
        for name in [NSWindow.didResizeNotification, NSWindow.didBecomeMainNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { n in Kit.shared.notePlaces(n.object as? NSWindow) }
        }
    }

    func application(_ app: NSApplication, open urls: [URL]) { log.note("app", "open", Fields([("urls", urls.map(\.absoluteString))])) }
    func applicationShouldTerminate(_ app: NSApplication) -> NSApplication.TerminateReply { log.note("app", "quit"); return .terminateNow }
    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        log.note("app", "reopen", Fields([("visible", hasVisibleWindows)])); return true
    }
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
}
