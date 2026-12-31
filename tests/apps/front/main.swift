// Prints the front app, the front window, the focused control and the pointer as one JSON line.
// It only reads. The focused control needs the Accessibility permission; without it, "focus" is null and "focus_error" says why.
import AppKit

func attribute(_ e: AXUIElement, _ name: String) -> CFTypeRef? {
    var out: CFTypeRef?
    return AXUIElementCopyAttributeValue(e, name as CFString, &out) == .success ? out : nil
}

func focus(_ pid: Int?) -> (Fields?, String?) {
    guard AXIsProcessTrusted() else { return (nil, "no_accessibility_permission") }
    guard let pid else { return (nil, "no_front_app") }
    let app = AXUIElementCreateApplication(pid_t(pid))
    AXUIElementSetMessagingTimeout(app, 2)
    var raw: CFTypeRef?
    let result = AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &raw)
    guard result == .success, let raw, CFGetTypeID(raw) == AXUIElementGetTypeID() else {
        return (nil, result == .noValue || result == .success ? "nothing_focused" : result == .cannotComplete ? "app_does_not_answer" : "ax_error_\(result.rawValue)")
    }
    let e = raw as! AXUIElement
    let text = { (name: String) in attribute(e, name) as? String }
    return (Fields([
        ("role", text(kAXRoleAttribute)), ("subrole", text(kAXSubroleAttribute)), ("id", text(kAXIdentifierAttribute)),
        ("title", text(kAXTitleAttribute)), ("description", text(kAXDescriptionAttribute)), ("value", text(kAXValueAttribute)),
    ]), nil)
}

let desk = Desk.read(), (focused, problem) = focus(desk.appPid)
print(json(Fields([
    ("app", desk.app ?? Null()), ("window", desk.window ?? Null()), ("focus", focused ?? Null()), ("focus_error", problem),
    ("pointer", Fields([("x", desk.pointer.x), ("y", desk.pointer.y)])),
])))
