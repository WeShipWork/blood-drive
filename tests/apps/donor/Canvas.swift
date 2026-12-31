// The canvas page: two areas that write down the raw events that they receive. The paper page: a text that no other program sees.
import AppKit

/// Draws a dot for each press and a line for each drag, so a picture shows them too.
final class Canvas: TopView {
    let id: String
    /// False copies the usual view of macOS: the first click on a window in the background only wakes the window.
    let firstMouse: Bool
    private var dots: [NSPoint] = [], line: [NSPoint] = []
    private(set) var moved = NSPoint.zero

    init(_ id: String, firstMouse: Bool) { self.id = id; self.firstMouse = firstMouse; super.init(frame: .zero) }
    required init?(coder: NSCoder) { nil }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { firstMouse }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }

    private func note(_ event: String, _ e: NSEvent, _ more: Fields = Fields()) {
        let p = convert(e.locationInWindow, from: nil)
        // The log already gets the window point, the button and the modifiers from the event at work.
        let local = Fields([("local_x", p.x), ("local_y", p.y)])
        Kit.shared.control(event, id, window, nil, local + more)
        if event == "down" { dots.append(p); line = [p] }
        if event == "drag" { line.append(p) }
        needsDisplay = true
    }
    override func mouseDown(with e: NSEvent) { window?.makeFirstResponder(self); note("down", e) }
    override func mouseUp(with e: NSEvent) { note("up", e) }
    override func mouseDragged(with e: NSEvent) { note("drag", e) }
    override func rightMouseDown(with e: NSEvent) { note("down", e) }
    override func rightMouseUp(with e: NSEvent) { note("up", e) }
    override func rightMouseDragged(with e: NSEvent) { note("drag", e) }
    override func otherMouseDown(with e: NSEvent) { note("down", e) }
    override func otherMouseUp(with e: NSEvent) { note("up", e) }
    override func otherMouseDragged(with e: NSEvent) { note("drag", e) }
    override func mouseMoved(with e: NSEvent) { note("move", e) }
    override func mouseEntered(with e: NSEvent) { Kit.shared.control("enter", id, window) }
    override func mouseExited(with e: NSEvent) { Kit.shared.control("leave", id, window) }
    override func magnify(with e: NSEvent) { note("magnify", e, Fields([("amount", e.magnification)])) }
    override func scrollWheel(with e: NSEvent) {
        moved.x += e.scrollingDeltaX; moved.y += e.scrollingDeltaY
        note("scroll", e, Fields([("dx", e.scrollingDeltaX), ("dy", e.scrollingDeltaY), ("total", [Double(moved.x), Double(moved.y)])]))
    }
    override func keyDown(with e: NSEvent) { key("key_down", e) }
    override func keyUp(with e: NSEvent) { key("key_up", e) }
    override func flagsChanged(with e: NSEvent) { Kit.shared.control("modifiers", id, window, nil, Fields([("key_code", Int(e.keyCode))])) }
    private func key(_ event: String, _ e: NSEvent) {
        Kit.shared.control(event, id, window, e.characters, Fields([("key_code", Int(e.keyCode)), ("repeat", e.isARepeat)]))
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways], owner: self))
    }
    override func draw(_ r: NSRect) {
        NSColor.systemRed.withAlphaComponent(firstMouse ? 0.25 : 0.1).setFill(); bounds.fill()
        NSColor.black.setFill()
        for d in dots { NSBezierPath(ovalIn: NSRect(x: d.x - 3, y: d.y - 3, width: 6, height: 6)).fill() }
        if let first = line.first { let b = NSBezierPath(); b.move(to: first); line.dropFirst().forEach(b.line); NSColor.systemRed.setStroke(); b.lineWidth = 2; b.stroke() }
    }
}

/// Draws its own text and tells accessibility nothing, as the windows of GnuCash and of many games do.
final class Paper: TopView {
    private(set) var text = ""
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func mouseDown(with e: NSEvent) { window?.makeFirstResponder(self) }
    override func keyDown(with e: NSEvent) { text += e.characters ?? ""; Kit.shared.control("change", "paper", window, text); needsDisplay = true }
    override func draw(_ r: NSRect) {
        NSColor.textBackgroundColor.setFill(); bounds.fill()
        (text as NSString).draw(in: bounds.insetBy(dx: 12, dy: 12), withAttributes: [.font: NSFont.systemFont(ofSize: 16), .foregroundColor: NSColor.textColor])
    }
}

/// Draws a row of buttons and a list by itself, and tells accessibility nothing about them. A press on one logs its name.
final class Painted: TopView {
    static let spots: [(String, NSRect)] = [
        ("Save", NSRect(x: 20, y: 16, width: 90, height: 28)), ("Reconcile", NSRect(x: 130, y: 16, width: 110, height: 28)), ("Remove", NSRect(x: 260, y: 16, width: 90, height: 28)),
        ("Receipt 4827", NSRect(x: 20, y: 80, width: 200, height: 24)), ("Remove", NSRect(x: 260, y: 80, width: 90, height: 24)),
    ]
    private var said = "Ready"
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func mouseDown(with e: NSEvent) {
        let p = convert(e.locationInWindow, from: nil)
        guard let hit = Self.spots.first(where: { $0.1.contains(p) }) else { return }
        said = "Chosen: \(hit.0)"; Kit.shared.control("press", "painted", window, hit.0); needsDisplay = true
    }
    override func draw(_ r: NSRect) {
        NSColor.textBackgroundColor.setFill(); bounds.fill()
        let ink: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.textColor]
        for (name, box) in Self.spots {
            NSColor.separatorColor.setStroke(); NSBezierPath(roundedRect: box, xRadius: 5, yRadius: 5).stroke()
            (name as NSString).draw(at: NSPoint(x: box.minX + 10, y: box.minY + 5), withAttributes: ink)
        }
        (said as NSString).draw(at: NSPoint(x: 20, y: 150), withAttributes: ink)
    }
}

/// A label that lets each click through to what lies below it.
final class Words: NSTextField {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

extension Stage {
    func paper(_ p: TopView) {
        let sheet = p.put(Paper(frame: .zero), 0, 0, p.bounds.width, p.bounds.height); sheet.autoresizingMask = [.width, .height]
        donor.status.setAccessibilityElement(false); donor.status.cell?.setAccessibilityElement(false)
    }
    func painted(_ p: TopView) {
        let sheet = p.put(Painted(frame: .zero), 0, 0, p.bounds.width, p.bounds.height); sheet.autoresizingMask = [.width, .height]
        donor.status.setAccessibilityElement(false); donor.status.cell?.setAccessibilityElement(false)
    }
    func canvas(_ p: TopView) {
        let free = p.put(Canvas("canvas", firstMouse: true), 20, 16, 480, 240); kit.name(free, "canvas", "Canvas")
        // A row of a list is often only words for accessibility, and the list below takes the click.
        let _ = p.put(Words(labelWithString: "Blood type"), 380, 220, 100, 18)
        let strict = p.put(Canvas("strict-canvas", firstMouse: false), 20, 272, 480, 120); kit.name(strict, "strict-canvas", "Strict canvas")
    }
}
