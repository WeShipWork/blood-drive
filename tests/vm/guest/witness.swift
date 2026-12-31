// Looks at the desktop without any driver.
//   witness state       the front app, the front window, the pointer and all windows, as JSON
//   witness watch       one line each time the front app, the front window or the pointer changes, or an app behind opens a
//                       menu, until input closes
//   witness shown       every visible window on every layer, also the prompts of macOS, one JSON object on each line
//   witness park X Y    puts the pointer somewhere
import AppKit

// macOS sorts the list from front to back only when it holds nothing but the windows on the screen.
// The cursor of an agent is drawn into a window of its driver, directly above the target. Clicks go through it and it holds
// no work of the person, so it is not the front window.
let drivers = ["Blood Drive", "Cua Driver"]
func windows(_ which: CGWindowListOption, layer: CGWindowLevelKey = .normalWindow) -> [[String: Any]] {
    let level = Int(CGWindowLevelForKey(layer))
    return (CGWindowListCopyWindowInfo([which, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]).filter { ($0["kCGWindowLayer"] as? Int) == level && !drivers.contains($0["kCGWindowOwnerName"] as? String ?? "") }
}
func look() -> String {
    // An app gets a share of the menu bar on each display. It is a window of 30 points, and it can lie over all others.
    let front = windows(.optionOnScreenOnly).first { ($0["kCGWindowBounds"] as! [String: Double])["Height"] != 30 }
    let pointer = CGEvent(source: nil)!.location
    let app = NSWorkspace.shared.frontmostApplication
    let menu = windows(.optionOnScreenOnly, layer: .popUpMenuWindow).first { ($0["kCGWindowOwnerPID"] as? Int32) != app?.processIdentifier }
    let open = menu.map { " menu of \($0["kCGWindowOwnerName"] ?? "-")" } ?? ""
    return "app=\(app?.localizedName ?? "-") pid=\(app?.processIdentifier ?? 0) window=\(front?["kCGWindowNumber"] ?? "-") pointer=\(Int(pointer.x)),\(Int(pointer.y))\(open)"
}
let args = CommandLine.arguments
switch args.count > 1 ? args[1] : "" {
case "state":
    let list = windows(.optionAll).map { w -> [String: Any] in
        let b = w["kCGWindowBounds"] as! [String: Any]
        return ["id": w["kCGWindowNumber"]!, "pid": w["kCGWindowOwnerPID"]!, "app": w["kCGWindowOwnerName"] ?? "", "shown": w["kCGWindowIsOnscreen"] ?? false, "x": b["X"]!, "y": b["Y"]!, "width": b["Width"]!, "height": b["Height"]!]
    }
    print(String(data: try! JSONSerialization.data(withJSONObject: ["front": look(), "windows": list]), encoding: .utf8)!)
case "shown":
    for w in CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]] {
        let line = ["app": w["kCGWindowOwnerName"] ?? "", "pid": w["kCGWindowOwnerPID"]!, "id": w["kCGWindowNumber"]!, "layer": w["kCGWindowLayer"]!, "bounds": w["kCGWindowBounds"]!]
        print(String(data: try! JSONSerialization.data(withJSONObject: line), encoding: .utf8)!)
    }
case "watch":
    setbuf(stdout, nil)
    Thread { while readLine() != nil {}; exit(0) }.start()
    var last = ""
    while true {
        let now = look()
        if now != last { print(now); last = now }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
    }
case "park":
    CGWarpMouseCursorPosition(CGPoint(x: Double(args[2])!, y: Double(args[3])!))
default: exit(2)
}
