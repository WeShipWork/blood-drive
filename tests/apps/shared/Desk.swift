// What a person sees and uses now: the front app, the front window and the pointer.
import AppKit

struct Desk {
    var app: Fields?, appPid: Int?
    var window: Fields?, windowID: Int?
    var pointer: CGPoint

    /// Reads only. Needs no permission. The window title stays out when macOS hides it from this program.
    static func read() -> Desk {
        let front = NSWorkspace.shared.frontmostApplication
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return Desk(app: front.map(appFields), appPid: front.map { Int($0.processIdentifier) }, top: topWindow(list), pointer: CGEvent(source: nil)?.location ?? .zero)
    }

    init(app: Fields?, appPid: Int?, top: [String: Any]?, pointer: CGPoint) {
        self.app = app; self.appPid = appPid; self.pointer = pointer
        window = top.map(windowFields); windowID = top?[kCGWindowNumber as String] as? Int
    }
}

/// The list goes from front to back. Layer 0 holds the normal windows; menus and overlays have other layers.
/// While an app comes to the front, macOS shows a copy of its menu bar for a moment in layer 0, and that is no window of the app.
func topWindow(_ list: [[String: Any]]) -> [String: Any]? {
    list.first { ($0[kCGWindowLayer as String] as? Int) == 0 && (($0[kCGWindowAlpha as String] as? Double) ?? 1) > 0 && !isMenuBar($0) }
}

/// A strip along the top edge of the display. A window that a person can use starts below the menu bar.
func isMenuBar(_ w: [String: Any]) -> Bool {
    guard let b = w[kCGWindowBounds as String] as? [String: Any], let x = b["X"] as? Double, let y = b["Y"] as? Double,
          let width = b["Width"] as? Double, let height = b["Height"] as? Double else { return false }
    return x == 0 && y == 0 && height <= 44 && width >= 640
}

func windowFields(_ w: [String: Any]) -> Fields {
    let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
    return Fields([
        ("window_id", w[kCGWindowNumber as String] as? Int), ("owner", w[kCGWindowOwnerName as String] as? String),
        ("pid", w[kCGWindowOwnerPID as String] as? Int), ("title", w[kCGWindowName as String] as? String),
        ("frame", ["X", "Y", "Width", "Height"].map { (b[$0] as? Double) ?? 0 }),
    ])
}

func appFields(_ a: NSRunningApplication) -> Fields {
    Fields([("name", a.localizedName), ("pid", Int(a.processIdentifier)), ("bundle_id", a.bundleIdentifier)])
}
