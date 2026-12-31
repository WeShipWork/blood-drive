// Start of every test app: the window place, the log and the plain menu.
import AppKit

let commonValues: Set<String> = ["log", "title", "at", "size"]
private var noNap: NSObjectProtocol?

/// Prepares the app and its log. Call it before any window exists.
func prepare(_ app: NSApplication, log path: String, title: String) {
    // These settings live in memory only. Without them macOS may correct the text that a test types.
    var fixed = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
    for key in ["NSAutomaticSpellingCorrectionEnabled", "NSAutomaticQuoteSubstitutionEnabled", "NSAutomaticDashSubstitutionEnabled",
                "NSAutomaticPeriodSubstitutionEnabled", "NSAutomaticCapitalizationEnabled", "NSAutomaticTextReplacementEnabled",
                "NSAutomaticInlinePredictionEnabled", "WebAutomaticSpellingCorrectionEnabled", "NSQuitAlwaysKeepsWindows"] { fixed[key] = false }
    fixed["ApplePersistenceIgnoreState"] = true
    UserDefaults.standard.setVolatileDomain(fixed, forName: UserDefaults.argumentDomain)
    // A covered app may be slowed down by macOS. That would make the log late.
    noNap = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "The test log must be on time")
    log = EventLog(path: path, app: title)
    log.isActive = { [unowned app] in app.isActive }
    app.setActivationPolicy(.regular)
    lightLook(app)
}

/// One look in every run, also when the desktop is dark. The unit tests use it too, so their pictures show the real pages.
func lightLook(_ app: NSApplication) { app.appearance = NSAppearance(named: .aqua) }

/// Shows a window. Without `activate` the app stays in the background and its window goes on top of the others.
func show(_ w: NSWindow, activate: Bool) {
    if activate { w.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true) }
    else { w.makeKeyAndOrderFront(nil) }
    WindowNotes.shared.opened(w)
}

func item(_ title: String, _ action: Selector?, _ key: String = "", _ mods: NSEvent.ModifierFlags = .command) -> NSMenuItem {
    let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
    i.keyEquivalentModifierMask = mods
    return i
}

func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
    let holder = NSMenuItem(title: title, action: nil, keyEquivalent: ""), menu = NSMenu(title: title)
    items.forEach { menu.addItem($0) }
    holder.submenu = menu
    return holder
}

func appMenu(_ name: String) -> NSMenuItem {
    submenu(name, [
        item("About \(name)", #selector(NSApplication.orderFrontStandardAboutPanel(_:))), .separator(),
        item("Hide \(name)", #selector(NSApplication.hide(_:)), "h"), .separator(),
        item("Quit \(name)", #selector(NSApplication.terminate(_:)), "q"),
    ])
}

func editMenu() -> NSMenuItem {
    submenu("Edit", [
        item("Undo", Selector(("undo:")), "z"), item("Redo", Selector(("redo:")), "z", [.command, .shift]), .separator(),
        item("Cut", #selector(NSText.cut(_:)), "x"), item("Copy", #selector(NSText.copy(_:)), "c"),
        item("Paste", #selector(NSText.paste(_:)), "v"), item("Select All", #selector(NSText.selectAll(_:)), "a"),
    ])
}
