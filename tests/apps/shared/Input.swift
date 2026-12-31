// Writes down each mouse, scroll and key event that reaches the app, before any control sees it.
import AppKit

final class Input {
    static let shared = Input()
    /// The event that the app handles now. nil while no event is at work, so also during an accessibility call.
    private(set) var current: NSEvent?
    private var depth = 0
    private var recent: [NSEvent] = []
    private var held: Set<Int> = []

    static let wanted: [NSEvent.EventType: String] = [
        .leftMouseDown: "mouse_down", .leftMouseUp: "mouse_up", .leftMouseDragged: "mouse_drag",
        .rightMouseDown: "mouse_down", .rightMouseUp: "mouse_up", .rightMouseDragged: "mouse_drag",
        .otherMouseDown: "mouse_down", .otherMouseUp: "mouse_up", .otherMouseDragged: "mouse_drag",
        .mouseMoved: "mouse_move", .scrollWheel: "scroll",
        .keyDown: "key_down", .keyUp: "key_up", .flagsChanged: "modifiers",
        .magnify: "magnify", .swipe: "swipe", .rotate: "rotate", .smartMagnify: "smart_magnify",
    ]

    func handle(_ e: NSEvent, _ body: () -> Void) {
        note(e)
        let before = current
        depth += 1; current = e
        body()
        depth -= 1; current = before
    }

    /// A control that tracks the mouse takes the next events itself. They pass here, not through sendEvent.
    func dequeued(_ e: NSEvent) {
        note(e)
        if depth > 0, Input.wanted[e.type] != nil { current = e }
    }

    private func note(_ e: NSEvent) {
        guard let name = Input.wanted[e.type], !recent.contains(where: { $0 === e }) else { return }
        // The events are kept alive here, so a new event never has the identity of an old one.
        recent.append(e); if recent.count > 32 { recent.removeFirst() }
        if name == "mouse_down" { held.insert(e.buttonNumber) }
        if name == "mouse_up" { held.remove(e.buttonNumber) }
        let w = e.window
        log.note("input", name, Fields([("control", target(e)), ("window", w?.title), ("window_id", w.flatMap(windowID))]) + eventFields(e, held: held))
    }

    private func target(_ e: NSEvent) -> String? {
        guard let w = e.window else { return nil }
        if e.type == .keyDown || e.type == .keyUp || e.type == .flagsChanged { return Kit.shared.id(of: w.firstResponder) }
        // The frame view (title bar included) is the parent of the content view. hitTest wants its parent's coordinates.
        return Kit.shared.id(of: w.contentView?.superview?.hitTest(e.locationInWindow))
    }
}

/// Where the pointer event was, and which button and modifiers it had.
func pointerFields(_ e: NSEvent) -> Fields {
    var f = Fields()
    if e.type != .keyDown, e.type != .keyUp, e.type != .flagsChanged {
        if let w = e.window {
            let p = windowPoint(e.locationInWindow, frameHeight: w.frame.height)
            f.pairs += [("x", p.x), ("y", p.y)]
        }
        if let p = e.cgEvent?.location { f.pairs += [("screen_x", p.x), ("screen_y", p.y)] }
        switch e.type {
        case .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp:
            f.pairs += [("button", e.buttonNumber), ("clicks", e.clickCount)]
        case .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
            f.pairs += [("button", e.buttonNumber)]
        default: break
        }
    }
    f.pairs += [("modifiers", modifierNames(e.modifierFlags))]
    return f
}

func eventFields(_ e: NSEvent, held: Set<Int>) -> Fields {
    var f = pointerFields(e)
    switch e.type {
    case .keyDown, .keyUp:
        f.pairs += [("key", e.characters), ("key_plain", e.charactersIgnoringModifiers), ("key_code", Int(e.keyCode)), ("repeat", e.isARepeat)]
    case .flagsChanged:
        f.pairs += [("key_code", Int(e.keyCode))]
    case .scrollWheel:
        f.pairs += [("dx", e.scrollingDeltaX), ("dy", e.scrollingDeltaY), ("precise", e.hasPreciseScrollingDeltas), ("momentum", !e.momentumPhase.isEmpty)]
    case .magnify: f.pairs += [("amount", e.magnification)]
    case .rotate: f.pairs += [("amount", Double(e.rotation))]
    case .swipe: f.pairs += [("dx", e.deltaX), ("dy", e.deltaY)]
    default: f.pairs += [("buttons", held.sorted())]
    }
    // The process that made the event: 0 is real hardware, another number is a program.
    f.pairs += [("source_pid", (e.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID)).map { Int($0) })]
    return f
}

/// The application object of every test app.
final class LoggedApplication: NSApplication {
    override func nextEvent(matching mask: NSEvent.EventTypeMask, until expiration: Date?, inMode mode: RunLoop.Mode, dequeue: Bool) -> NSEvent? {
        let e = super.nextEvent(matching: mask, until: expiration, inMode: mode, dequeue: dequeue)
        if dequeue, let e { Input.shared.dequeued(e) }
        return e
    }
    override func sendEvent(_ e: NSEvent) { Input.shared.handle(e) { super.sendEvent(e) } }
}
