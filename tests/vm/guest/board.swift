// A window of one plain color that does what its standard input says. tests/vm/cursor.py moves it around under a cursor.
//   board TITLE X,Y WIDTH,HEIGHT #RRGGBB      X and Y count from the top left corner of the display
//   board reduce on|off|?                     the setting "Reduce motion" of macOS, and what it was before
//   board layers                              the normal windows on the screen from front to back: number, frame and app
// It prints "ready ID", "ok" after each command, and "down X Y" for each press, measured from the corner of the window.
import AppKit

setbuf(stdout, nil)
let words = Array(CommandLine.arguments.dropFirst())
if words.first == "reduce" {
    print(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? "on" : "off")
    let services = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_NOW)!
    let turn = unsafeBitCast(dlsym(services, "_AXInterfaceSetReduceMotionEnabled")!, to: (@convention(c) (Bool) -> Void).self)
    if words[1] != "?" { turn(words[1] == "on") }
    exit(0)
}
if words.first == "layers" {
    for w in CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]] where (w["kCGWindowLayer"] as! Int) == 0 {
        let r = CGRect(dictionaryRepresentation: w["kCGWindowBounds"] as! CFDictionary)!
        print(w["kCGWindowNumber"]!, "\(Int(r.minX)),\(Int(r.minY)),\(Int(r.width)),\(Int(r.height))", w["kCGWindowOwnerName"] ?? "")
    }
    exit(0)
}
func pair(_ s: String) -> CGPoint { let p = s.split(separator: ",").map { Double($0)! }; return CGPoint(x: p[0], y: p[1]) }

final class Face: NSView {
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with e: NSEvent) { let p = convert(e.locationInWindow, from: nil); print("down \(Int(p.x)) \(Int(p.y))") }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let (at, size, color) = (pair(words[1]), pair(words[2]), Int(words[3].dropFirst(), radix: 16)!)
func frame(_ p: CGPoint) -> NSRect { NSRect(x: p.x, y: NSScreen.screens[0].frame.height - p.y - size.y, width: size.x, height: size.y) }
// No title bar, so a press at any point is a press on the face.
final class Plain: NSWindow { override var canBecomeKey: Bool { true }; override var canBecomeMain: Bool { true } }
let window = Plain(contentRect: frame(at), styleMask: [.borderless, .miniaturizable, .resizable], backing: .buffered, defer: false)
window.title = words[0]
window.backgroundColor = NSColor(srgbRed: Double(color >> 16) / 255, green: Double(color >> 8 & 255) / 255, blue: Double(color & 255) / 255, alpha: 1)
window.collectionBehavior = [.fullScreenPrimary]
window.contentView = Face()
window.orderFrontRegardless()
Thread {
    while let line = readLine() {
        let w = line.split(separator: " ").map(String.init)
        DispatchQueue.main.async {
            switch w[0] {
            case "move": window.setFrame(frame(pair(w[1])), display: true)
            case "front": window.orderFrontRegardless()
            case "activate": NSApp.activate(ignoringOtherApps: true); window.makeKeyAndOrderFront(nil)
            case "minimize": window.miniaturize(nil)
            case "restore": window.deminiaturize(nil)
            case "full": window.toggleFullScreen(nil)
            case "close": window.orderOut(nil)
            default: print("unknown \(line)")
            }
            print("ok")
        }
    }
    exit(0)
}.start()
DispatchQueue.main.async { print("ready \(window.windowNumber)") }
app.run()
