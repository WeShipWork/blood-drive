// What all test apps share: the names of the controls, and the watch on their values.
import AppKit

var log: EventLog!

/// Keeps the name of each control, and looks at each value 20 times a second.
/// The look finds a change that the app was never told about, for example an accessibility
/// write that changes the text of a field but does not run its action.
final class Kit {
    static let shared = Kit()

    final class Watch {
        weak var view: NSView?
        let id: String
        let read: () -> Any
        var last: String
        init(_ view: NSView, _ id: String, _ read: @escaping () -> Any) { self.view = view; self.id = id; self.read = read; last = json(read()) }
    }

    private let ids = NSMapTable<AnyObject, NSString>.weakToStrongObjects()
    private(set) var watches: [Watch] = []
    private var boxes: [ActionBox] = []
    private var timer: Timer?
    /// Runs after each control event. Donor shows the event in its status line.
    var afterControl: (String, String, Any?) -> Void = { _, _, _ in }

    /// Gives a control its fixed id, and a spoken name if it has no title of its own.
    @discardableResult
    func name<V: NSView>(_ view: V, _ id: String, _ label: String? = nil) -> V {
        ids.setObject(id as NSString, forKey: view)
        // For most controls accessibility shows the cell and hides the view. The cell does not take these from the view.
        let shown: [NSAccessibilityProtocol] = [view] + ((view as? NSControl)?.cell.map { [$0] } ?? [])
        for e in shown {
            e.setAccessibilityIdentifier(id)
            if let label { e.setAccessibilityLabel(label) }
        }
        return view
    }

    /// True if this very view has a name.
    func owns(_ view: NSView) -> Bool { ids.object(forKey: view) != nil }

    /// Where each control is now: [left, top, width, height] in the window, from its top left corner.
    /// A control that nobody can see is not in the list.
    func places(_ root: NSView) -> Fields {
        guard let height = root.window?.frame.height else { return Fields() }
        var found: [(String, Any?)] = []
        func visit(_ v: NSView) {
            guard !v.isHidden else { return }
            if let id = ids.object(forKey: v), let r = visiblePart(v) {
                found.append((id as String, [r.minX, height - r.maxY, r.width, r.height].map { Double($0) }))
            }
            v.subviews.forEach(visit)
        }
        visit(root)
        return Fields(found)
    }

    private var placesDue: Set<ObjectIdentifier> = []
    /// Writes the places a moment later, so one scroll or one resize gives one line.
    func notePlaces(_ w: NSWindow?) {
        guard let w, placesDue.insert(ObjectIdentifier(w)).inserted else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self else { return }
            placesDue.remove(ObjectIdentifier(w)); look()
            guard let root = w.contentView else { return }
            log.note("app", "places", Fields([("window", w.title), ("window_id", windowID(w)), ("controls", places(root))]))
        }
    }

    /// The id of the nearest named control: the view itself or a view around it.
    func id(of responder: NSResponder?) -> String? {
        var next = responder
        // A field in edit mode gives the keyboard to a shared text view whose delegate is the field.
        if let editor = next as? NSTextView, editor.isFieldEditor, let owner = editor.delegate as? NSResponder { next = owner }
        while let r = next {
            if let id = ids.object(forKey: r) { return id as String }
            next = (r as? NSView)?.superview
        }
        return nil
    }

    func watch(_ view: NSView, _ read: @escaping () -> Any) {
        guard let id = id(of: view) else { preconditionFailure("name the control before you watch it") }
        watches.append(Watch(view, id, read))
    }

    func forget(_ view: NSView) {
        watches.removeAll { w in w.view.map { $0 === view || $0.isDescendant(of: view) } ?? true }
    }

    func value(_ id: String) -> Any? { watches.last { $0.id == id && $0.view != nil }?.read() }

    /// Writes "change" for each value that differs from the last one that the log has.
    func look() {
        watches.removeAll { $0.view == nil }
        for w in watches {
            let value = w.read(), text = json(value)
            guard text != w.last else { continue }
            w.last = text
            control("change", w.id, w.view?.window, value)
        }
    }

    func start() {
        let t = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in self?.look() }
        // Common modes: the look also runs while a menu, a drag or an alert is open.
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// Writes one line about a control. The pointer fields are there only when a mouse or key event is at work,
    /// so a press without them came through accessibility.
    func control(_ event: String, _ id: String, _ window: NSWindow?, _ value: Any? = nil, _ more: Fields = Fields()) {
        let cause = Input.shared.current.map { pointerFields($0) } ?? Fields()
        log.note("control", event, Fields([("control", id), ("window", window?.title), ("window_id", window.flatMap(windowID)), ("value", value)]) + more + cause)
        afterControl(event, id, value)
    }

    /// Runs `body` when the control sends its action. The value is looked at first, so "change" comes before "action".
    func onAction(_ c: NSControl, _ event: String = "action", _ body: @escaping () -> Void = {}) {
        let box = ActionBox { [weak self, weak c] in
            guard let self, let c, let id = self.id(of: c) else { return }
            self.look()
            self.control(event, id, c.window, self.value(id))
            body()
        }
        boxes.append(box)
        c.target = box; c.action = #selector(ActionBox.fire)
    }
}

final class ActionBox: NSObject {
    let run: () -> Void
    init(_ run: @escaping () -> Void) { self.run = run }
    @objc func fire(_ sender: Any?) { run() }
}

/// The part of a view that a person can see, in window coordinates, or nil.
/// NSView.visibleRect does not fit here: since macOS 14 a view does not clip its children, and it counts what a scroll area hides.
func visiblePart(_ v: NSView) -> NSRect? {
    var r = v.convert(v.bounds, to: nil), up = v.superview
    while let u = up {
        // The content view is the last one that matters: the window cuts off everything outside.
        if u is NSClipView || u.clipsToBounds || u === v.window?.contentView { r = r.intersection(u.convert(u.bounds, to: nil)) }
        up = u.superview
    }
    return r.width > 0 && r.height > 0 ? r : nil
}

func windowID(_ w: NSWindow) -> Int? { w.windowNumber > 0 ? w.windowNumber : nil }

func press(_ title: String, _ id: String, _ body: @escaping () -> Void = {}) -> NSButton {
    let b = NSButton(title: title, target: nil, action: nil)
    Kit.shared.name(b, id); Kit.shared.onAction(b, "press", body)
    return b
}

/// Writes down each window event that a driver could cause.
final class WindowNotes {
    static let shared = WindowNotes()
    private var focus: [ObjectIdentifier: NSKeyValueObservation] = [:]
    private var lastFocus: [ObjectIdentifier: String] = [:]

    func start() {
        let events: [(NSNotification.Name, String)] = [
            (NSWindow.didBecomeKeyNotification, "key"), (NSWindow.didResignKeyNotification, "resign_key"),
            (NSWindow.didBecomeMainNotification, "main"), (NSWindow.didResignMainNotification, "resign_main"),
            (NSWindow.didMoveNotification, "move"), (NSWindow.didResizeNotification, "resize"),
            (NSWindow.didMiniaturizeNotification, "minimize"), (NSWindow.didDeminiaturizeNotification, "restore"),
            (NSWindow.willCloseNotification, "close"), (NSWindow.didEnterFullScreenNotification, "fullscreen"),
            (NSWindow.didExitFullScreenNotification, "leave_fullscreen"),
        ]
        for (name, event) in events {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] n in
                guard let w = n.object as? NSWindow else { return }
                self?.note(event, w)
                if event == "close" { self?.focus[ObjectIdentifier(w)] = nil; self?.lastFocus[ObjectIdentifier(w)] = nil }
            }
        }
        let center = NotificationCenter.default
        center.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: nil) { _ in log.note("app", "active") }
        center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: nil) { _ in log.note("app", "inactive") }
        center.addObserver(forName: NSApplication.didHideNotification, object: nil, queue: nil) { _ in log.note("app", "hide") }
        center.addObserver(forName: NSApplication.didUnhideNotification, object: nil, queue: nil) { _ in log.note("app", "unhide") }
    }

    func note(_ event: String, _ w: NSWindow) {
        log.note("window", event, Fields([("window", w.title), ("window_id", windowID(w)), ("frame", frameList(w)), ("screen", w.screen?.localizedName)]))
    }

    /// Call once for each window: it writes "open", then each change of the focused control.
    func opened(_ w: NSWindow) {
        note("open", w)
        focus[ObjectIdentifier(w)] = w.observe(\.firstResponder, options: [.initial, .new]) { [weak self] w, _ in
            // The field editor gets its delegate just after it becomes the first responder.
            DispatchQueue.main.async { self?.noteFocus(w) }
        }
    }

    private func noteFocus(_ w: NSWindow) {
        let id = Kit.shared.id(of: w.firstResponder) ?? "none"
        guard lastFocus[ObjectIdentifier(w)] != id else { return }
        lastFocus[ObjectIdentifier(w)] = id
        log.note("control", "focus", Fields([("control", id), ("window", w.title), ("window_id", windowID(w))]))
    }
}
