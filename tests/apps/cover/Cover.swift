// Cover: stands for the person's own app. It sits in front, holds the keyboard, and writes down
// every loss of focus, every key, every move of the pointer and every change of the front window.
import AppKit

let coverValues = commonValues, coverSwitches: Set<String> = ["quiet"]

final class Cover: NSObject, NSApplicationDelegate, NSTextViewDelegate {
    let title: String, at: (Double, Double), size: (Double, Double), quiet: Bool
    var window: NSWindow!
    let area = NSTextView.scrollableTextView()
    var typed: NSTextView { area.documentView as! NSTextView }
    private var last: (app: Int?, window: Int?, pointer: CGPoint)?
    private var timer: Timer?

    init(title: String, at: (Double, Double), size: (Double, Double), quiet: Bool) { self.title = title; self.at = at; self.size = size; self.quiet = quiet }

    func applicationDidFinishLaunching(_ n: Notification) {
        let bar = NSMenu(); [appMenu("Cover"), editMenu()].forEach { bar.addItem($0) }; NSApp.mainMenu = bar
        WindowNotes.shared.start(); Kit.shared.start()
        makeWindow()
        show(window, activate: !quiet)
        window.makeFirstResponder(typed)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: nil) { n in
            guard let a = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            log.note("desk", "app_activated", Fields([("front_app", appFields(a))]))
        }
        let t = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in self?.look(Desk.read()) }
        RunLoop.main.add(t, forMode: .common); timer = t
        log.note("app", "ready", Fields([("window", window.title), ("window_id", windowID(window)), ("frame", frameList(window))]))
    }

    func makeWindow() {
        window = NSWindow(contentRect: .zero, styleMask: [.titled, .resizable], backing: .buffered, defer: true)
        window.title = title; window.isReleasedWhenClosed = false; window.isRestorable = false; window.tabbingMode = .disallowed
        window.setFrame(appKitFrame(at: at, size: size, screenHeight: screenHeight()), display: false)
        area.frame = window.contentLayoutRect; window.contentView = area
        typed.isRichText = false; typed.font = .monospacedSystemFont(ofSize: 14, weight: .regular); typed.delegate = self
        typed.backgroundColor = NSColor(red: 0.85, green: 0.9, blue: 1, alpha: 1); typed.textColor = .black
        Kit.shared.name(typed, "cover-text", "Cover text")
        Kit.shared.watch(typed) { [unowned typed] in typed.string }
    }

    /// Looks 50 times a second and writes only what changed. The first look is the start value.
    func look(_ d: Desk) {
        defer { last = (d.appPid, d.windowID, d.pointer) }
        if last == nil || last!.app != d.appPid { log.note("desk", "front_app", Fields([("front_app", d.app ?? Null())])) }
        if last == nil || last!.window != d.windowID { log.note("desk", "front_window", Fields([("front_window", d.window ?? Null())])) }
        if last == nil || last!.pointer != d.pointer { log.note("desk", "pointer", Fields([("screen_x", d.pointer.x), ("screen_y", d.pointer.y)])) }
    }

    func textDidChange(_ n: Notification) { Kit.shared.look() }
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
}
