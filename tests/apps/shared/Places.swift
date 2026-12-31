// Points and frames as the driver counts them: from the top left corner, in points.
import AppKit

/// A point of an event, counted from the top left corner of the window frame (title bar included).
func windowPoint(_ inWindow: NSPoint, frameHeight: CGFloat) -> NSPoint {
    NSPoint(x: inWindow.x, y: frameHeight - inWindow.y)
}

/// Turns "left, top" on the main screen into the bottom-left origin that AppKit wants.
func appKitFrame(at: (Double, Double), size: (Double, Double), screenHeight: Double) -> NSRect {
    NSRect(x: at.0, y: screenHeight - at.1 - size.1, width: size.0, height: size.1)
}

func screenHeight() -> Double { Double(NSScreen.screens.first?.frame.height ?? 0) }

/// The frame of a window as [left, top, width, height] on the screen.
func frameList(_ w: NSWindow) -> [Double] {
    [w.frame.minX, screenHeight() - w.frame.maxY, w.frame.width, w.frame.height].map { Double($0) }
}

func modifierNames(_ m: NSEvent.ModifierFlags) -> [String] {
    var names: [String] = []
    if m.contains(.command) { names.append("command") }
    if m.contains(.shift) { names.append("shift") }
    if m.contains(.option) { names.append("option") }
    if m.contains(.control) { names.append("control") }
    if m.contains(.function) { names.append("function") }
    if m.contains(.capsLock) { names.append("capsLock") }
    return names
}
