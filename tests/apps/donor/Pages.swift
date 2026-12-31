// The pages of Donor with buttons, text, choices, tables and scroll areas.
import AppKit

typealias Build = (Stage, TopView) -> Void
let pages: [(name: String, title: String, build: Build)] = [
    ("buttons", "Buttons", { $0.buttons($1) }), ("text", "Text", { $0.text($1) }), ("choices", "Choices", { $0.choices($1) }),
    ("table", "Table", { $0.table($1) }), ("outline", "Outline", { $0.outline($1) }), ("scroll", "Scroll", { $0.scroll($1) }),
    ("tabs", "Tabs", { $0.tabs($1) }), ("canvas", "Canvas", { $0.canvas($1) }), ("paper", "Paper", { $0.paper($1) }), ("painted", "Painted", { $0.painted($1) }), ("form", "Form", { $0.form($1) }), ("drag", "Drag", { $0.drag($1) }),
    ("dialogs", "Dialogs", { $0.dialogs($1) }), ("big", "Big", { $0.big($1) }), ("labels", "Labels", { $0.labels($1) }),
    ("changes", "Changes", { $0.changes($1) }), ("letter", "Letter", { $0.letter($1) }), ("welcome", "Welcome", { $0.welcome($1) }),
    ("signin", "Sign in", { $0.signin($1) }),
]
let pageNames = pages.map(\.name)

/// Builds the pages and owns what a view only points at: delegates, data and extra windows.
final class Stage: NSObject {
    unowned let donor: Donor
    var set: Settings { donor.set }
    var kit: Kit { Kit.shared }
    var keep: [AnyObject] = []
    var second: NSWindow?
    var popover: NSPopover?
    var inks: NSPanel?
    var news: NSWindow?
    init(_ donor: Donor) { self.donor = donor }

    // MARK: Buttons

    func buttons(_ p: TopView) {
        p.put(press("Donate", "donate"), 20, 16, 120, 32)
        let off = p.put(press("Disabled", "disabled"), 150, 16, 120, 32); off.isEnabled = false
        let main = p.put(press("Confirm", "confirm"), 280, 16, 120, 32); main.keyEquivalent = "\r"
        let pin = p.put(press("Pin", "pin"), 410, 16, 100, 32); pin.setButtonType(.pushOnPushOff)
        kit.watch(pin) { [unowned pin] in pin.state == .on }
        // Two buttons with one title: only the position or the id tells them apart.
        p.put(press("Save", "save-1"), 20, 56, 120, 32); p.put(press("Save", "save-2"), 150, 56, 120, 32)
        let icon = p.put(press("", "icon"), 280, 56, 44, 32)
        icon.image = NSImage(systemSymbolName: "drop.fill", accessibilityDescription: nil); icon.imagePosition = .imageOnly
        kit.name(icon, "icon", "Blood drop")
        let unit = p.put(press("Unit 7", "unit-7"), 410, 56, 100, 32)
        let actions = ["Discard", "Print label"].map { name in
            NSAccessibilityCustomAction(name: name) { [unowned self, unowned unit] in
                kit.control("custom_action", "unit-7", unit.window, name); return true
            }
        }
        unit.cell?.setAccessibilityCustomActions(actions)   // The cell is what accessibility shows.

        let hover = p.put(HoverBox(), 20, 104, 250, 70)
        kit.name(hover, "hover-box", "Hover box")
        hover.button = hover.put(press("Reveal", "reveal"), 65, 28, 120, 32); hover.button.isHidden = true

        let context = p.put(ContextBox(), 280, 104, 230, 70)
        kit.name(context, "context-box", "Context box"); context.menu = donor.menus.context()

        p.text("Button list", 20, 186)
        let list = TopView(frame: NSRect(x: 0, y: 0, width: 230, height: 900))
        list.put(press("Near", "near"), 10, 8, 120, 32); list.put(press("Far below", "far-below"), 10, 850, 120, 32)
        p.put(scroller(list, "button-list", "Button list", vertical: true, horizontal: false), 20, 206, 250, 110)
        // This one lies left of the window. Accessibility shows it, the screen does not.
        p.put(press("Outside", "outside"), -400, 206, 120, 32)

        p.put(press("Show later", "show-later") { [unowned self, unowned p] in
            DispatchQueue.main.asyncAfter(deadline: .now() + set.delay) { [weak self, weak p] in
                guard let self, let p, p.superview != nil, !p.subviews.contains(where: { self.kit.id(of: $0) == "late" }) else { return }
                p.put(press("Late", "late"), 410, 206, 100, 32)
                kit.control("appear", "late", p.window); kit.notePlaces(p.window)
            }
        }, 280, 206, 120, 32)

        p.text("Hang seconds", 280, 254, 100)
        let seconds = p.put(NSTextField(string: json(set.hang)), 380, 252, 50, 22)
        kit.name(seconds, "hang-seconds", "Hang seconds")
        p.put(press("Hang", "hang") { [unowned seconds] in
            let time = min(max(seconds.doubleValue, 0), 600)
            log.note("app", "hang", Fields([("seconds", time)]))
            // The main thread really stops here: the app answers nothing until the time is over.
            Thread.sleep(forTimeInterval: time)
            log.note("app", "hang_end", Fields([("seconds", time)]))
        }, 440, 246, 80, 32)
    }

    // MARK: Text

    /// Two fields whose words make AutoFill of macOS 26 look at them, with a table that has the keyboard first.
    func form(_ p: TopView) {
        for (id, label, y) in [("title", "Title", 30.0), ("status", "Status", 74.0)] {
            let f = NSTextField(string: "Draft"); f.placeholderString = label
            p.text(label, 280, y + 3, 80); p.put(f, 360, y, 300, 24)
            kit.name(f, "form-\(id)", label); f.delegate = self; kit.onAction(f)
            kit.watch(f) { [unowned f] in f.currentEditor()?.string ?? f.stringValue }
        }
        let area = p.put(Canvas("form-side", firstMouse: true), 20, 20, 230, 300); kit.name(area, "form-side", "Side")
    }

    /// A name right before a password and nothing else that takes a text, as in each sign-in window.
    func signin(_ p: TopView) {
        for (f, id, label, y) in [(NSTextField(string: ""), "user-name", "User name", 30.0), (NSSecureTextField(string: ""), "pass-word", "Password", 74.0)] {
            p.text(label, 20, y + 3, 110); p.put(f, 140, y, 260, 24)
            kit.name(f, id, label); f.delegate = self; kit.onAction(f)
            kit.watch(f) { [unowned f] in f.currentEditor()?.string ?? f.stringValue }
        }
        p.put(press("Sign in", "sign-in"), 140, 120, 120, 32)
    }

    func text(_ p: TopView) {
        func field(_ f: NSTextField, _ id: String, _ label: String, _ y: CGFloat) {
            p.text(label, 20, y + 2, 110); p.put(f, 140, y, 260, 24)
            kit.name(f, id, label); f.delegate = self
            kit.watch(f) { [unowned f] in f.currentEditor()?.string ?? f.stringValue }
            kit.onAction(f)
        }
        field(NSTextField(string: ""), "full-name", "Full name", 16)
        field(NSSecureTextField(string: ""), "passcode", "Passcode", 50)
        field(NSSearchField(string: ""), "search", "Search donors", 84)
        let amount = NSTextField(string: "450"), format = NumberFormatter()
        format.locale = Locale(identifier: "en_US_POSIX"); format.numberStyle = .none; format.minimum = 0; format.maximum = 500
        amount.formatter = format
        field(amount, "amount", "Amount", 118)

        // The app takes this value only when editing ends. The label shows what the app has.
        let unit = NSTextField(string: "A-100")
        field(unit, "unit-number", "Unit number", 152)
        unit.cell?.sendsActionOnEndEditing = true
        let saved = p.text("Saved unit: A-100", 410, 154, 220); kit.name(saved, "saved-unit")
        kit.watch(saved) { [unowned saved] in saved.stringValue }
        committed["unit-number"] = { [unowned saved] in saved.stringValue = "Saved unit: \($0)" }

        let fixed = NSTextField(string: "Cannot change"); fixed.isEditable = false; fixed.isSelectable = true
        field(fixed, "read-only", "Read only", 186)
        let off = NSTextField(string: "Turned off"); off.isEnabled = false
        field(off, "disabled-field", "Disabled field", 220)

        p.text("Notes", 20, 256, 110)
        let area = NSTextView.scrollableTextView(), notes = area.documentView as! NSTextView
        p.put(area, 140, 256, 370, 140)
        notes.isRichText = false; notes.allowsUndo = true; notes.font = .systemFont(ofSize: 13); notes.delegate = self
        kit.name(notes, "notes", "Notes"); kit.watch(notes) { [unowned notes] in notes.string }
    }

    /// What the app does with a value after editing ends.
    var committed: [String: (String) -> Void] = [:]

    // MARK: Choices

    func choices(_ p: TopView) {
        let cold = p.put(NSButton(checkboxWithTitle: "Refrigerated", target: nil, action: nil), 20, 16, 160, 22)
        kit.name(cold, "refrigerated"); kit.watch(cold) { [unowned cold] in cold.state == .on }; kit.onAction(cold)
        let partial = p.put(NSButton(checkboxWithTitle: "Partial", target: nil, action: nil), 20, 44, 160, 22)
        partial.allowsMixedState = true; partial.state = .mixed
        kit.name(partial, "partial"); kit.onAction(partial)
        kit.watch(partial) { [unowned partial] in partial.state == .mixed ? "mixed" : partial.state == .on ? "on" : "off" }

        let group = p.put(TopView(), 20, 76, 160, 90)
        kit.name(group, "blood-type", "Blood type"); group.setAccessibilityElement(true); group.setAccessibilityRole(.radioGroup)
        var radios: [NSButton] = []
        for (i, type) in ["A", "B", "O"].enumerated() {
            let r = group.put(NSButton(radioButtonWithTitle: "Type \(type)", target: nil, action: nil), 0, CGFloat(i) * 28, 140, 22)
            r.state = i == 0 ? .on : .off
            kit.name(r, "type-\(type.lowercased())"); radios.append(r)
        }
        kit.watch(group) { [radios] in radios.first { $0.state == .on }?.title ?? "" }
        // Radio buttons with one action and one parent are one group for AppKit.
        let pick = ActionBox { [unowned self, unowned group] in
            kit.look(); kit.control("action", "blood-type", group.window, kit.value("blood-type"))
        }
        keep.append(pick)
        for r in radios { r.target = pick; r.action = #selector(ActionBox.fire) }

        p.text("Rh factor", 200, 18, 90)
        let rh = p.put(NSPopUpButton(frame: .zero, pullsDown: false), 290, 14, 160, 26)
        rh.addItems(withTitles: ["Positive", "Negative"]); rh.menu?.addItem(.separator()); rh.addItems(withTitles: ["Weak D", "Unknown"])
        rh.autoenablesItems = false; rh.item(withTitle: "Unknown")?.isEnabled = false
        kit.name(rh, "rh-factor", "Rh factor"); kit.watch(rh) { [unowned rh] in rh.titleOfSelectedItem ?? "" }; kit.onAction(rh)

        let more = p.put(NSPopUpButton(frame: .zero, pullsDown: true), 290, 48, 160, 26)
        more.addItems(withTitles: ["More", "Print", "Export"])
        kit.name(more, "more", "More actions"); kit.watch(more) { [unowned more] in more.titleOfSelectedItem ?? "" }; kit.onAction(more)

        p.text("City", 200, 86, 90)
        let city = p.put(NSComboBox(), 290, 82, 160, 26)
        city.addItems(withObjectValues: ["Austin", "Berlin", "Cairo", "Delhi", "Osaka"]); city.stringValue = "Austin"
        kit.name(city, "city", "City"); city.delegate = self
        kit.watch(city) { [unowned city] in city.currentEditor()?.string ?? city.stringValue }; kit.onAction(city)

        func slider(_ s: NSSlider, _ id: String, _ label: String) {
            kit.name(s, id, label); kit.watch(s) { [unowned s] in s.doubleValue }; kit.onAction(s)
        }
        p.text("Volume", 200, 120, 90)
        slider(p.put(NSSlider(value: 250, minValue: 0, maxValue: 500, target: nil, action: nil), 290, 118, 200, 24), "volume", "Volume")
        p.text("Speed", 200, 150, 90)
        let speed = p.put(NSSlider(value: 1, minValue: 0, maxValue: 4, target: nil, action: nil), 290, 146, 200, 28)
        speed.numberOfTickMarks = 5; speed.allowsTickMarkValuesOnly = true
        slider(speed, "speed", "Speed")
        let tall = p.put(NSSlider(value: 20, minValue: 0, maxValue: 100, target: nil, action: nil), 500, 14, 28, 150); tall.isVertical = true
        slider(tall, "level", "Level")

        p.text("Bags", 20, 182, 60)
        let bags = p.put(NSStepper(), 120, 178, 20, 28); bags.minValue = 0; bags.maxValue = 10; bags.integerValue = 2; bags.valueWraps = false
        let shown = p.text("2", 90, 182, 28); kit.name(shown, "bags-shown")
        kit.name(bags, "bags", "Bags"); kit.watch(bags) { [unowned bags] in bags.integerValue }
        kit.onAction(bags) { [unowned bags, unowned shown] in shown.stringValue = String(bags.integerValue) }

        p.text("Size", 200, 182, 90)
        let size = p.put(NSSegmentedControl(labels: ["Small", "Medium", "Large"], trackingMode: .selectOne, target: nil, action: nil), 288, 178, 220, 26)
        size.selectedSegment = 0
        kit.name(size, "bag-size", "Bag size"); kit.watch(size) { [unowned size] in size.label(forSegment: max(size.selectedSegment, 0)) ?? "" }; kit.onAction(size)

        p.text("Night mode", 20, 218, 80)
        let night = p.put(NSSwitch(), 110, 214, 50, 26)
        kit.name(night, "night-mode", "Night mode"); kit.watch(night) { [unowned night] in night.state == .on }; kit.onAction(night)

        func date(_ d: NSDatePicker, _ id: String, _ label: String, _ style: NSDatePicker.Style) {
            d.datePickerStyle = style; d.datePickerElements = .yearMonthDay
            d.locale = Locale(identifier: "en_US_POSIX"); d.timeZone = TimeZone(identifier: "UTC")
            var calendar = Calendar(identifier: .gregorian); calendar.timeZone = d.timeZone!; calendar.locale = d.locale; d.calendar = calendar
            d.dateValue = Date(timeIntervalSince1970: 1_768_435_200)   // 2026-01-15
            kit.name(d, id, label); kit.watch(d) { [unowned d] in dayText(d.dateValue) }; kit.onAction(d)
        }
        p.text("Donation date", 200, 218, 90)
        date(p.put(NSDatePicker(), 290, 214, 160, 26), "donation-date", "Donation date", .textFieldAndStepper)
        p.text("Next visit", 200, 254, 90)
        date(p.put(NSDatePicker(), 290, 254, 180, 160), "next-visit", "Next visit", .clockAndCalendar)
    }

    // MARK: Scroll

    /// A scroll area that writes "scroll" with the new position, whoever moved it.
    func scroller(_ document: NSView, _ id: String, _ label: String, vertical: Bool, horizontal: Bool) -> NSScrollView {
        let s = NSScrollView()
        s.hasVerticalScroller = vertical; s.hasHorizontalScroller = horizontal
        s.autohidesScrollers = false; s.borderType = .bezelBorder; s.documentView = document
        kit.name(s, id, label); noteScroll(s)
        return s
    }

    func noteScroll(_ s: NSScrollView) {
        s.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: s.contentView)
    }

    @objc private func scrolled(_ n: Notification) {
        guard let clip = n.object as? NSClipView, clip.window != nil, let id = kit.id(of: clip.enclosingScrollView) else { return }
        kit.control("scroll", id, clip.window, [Double(clip.bounds.minX), Double(clip.bounds.minY)])
        kit.notePlaces(clip.window)
    }

    func scroll(_ p: TopView) {
        let tall = TopView(frame: NSRect(x: 0, y: 0, width: 200, height: 100 * 24))
        for i in 1...100 { tall.text("Line \(i)", 8, CGFloat(i - 1) * 24 + 3, 120) }
        p.put(scroller(tall, "tall", "Tall list", vertical: true, horizontal: false), 20, 16, 220, 200)

        let wide = TopView(frame: NSRect(x: 0, y: 0, width: 40 * 90, height: 60))
        for i in 1...40 { wide.text("Column \(i)", CGFloat(i - 1) * 90 + 8, 20, 80) }
        p.put(scroller(wide, "wide", "Wide strip", vertical: false, horizontal: true), 20, 232, 220, 80)

        let outer = TopView(frame: NSRect(x: 0, y: 0, width: 900, height: 1200))
        outer.text("Outer top", 10, 8)
        let both = TopView(frame: NSRect(x: 0, y: 0, width: 800, height: 800))
        both.text("Inner top", 10, 8); both.put(press("Corner", "corner"), 660, 750, 120, 32)
        outer.put(scroller(both, "inner", "Inner area", vertical: true, horizontal: true), 20, 40, 260, 180)
        outer.put(press("Outer end", "outer-end"), 760, 1150, 120, 32)
        p.put(scroller(outer, "outer", "Outer area", vertical: true, horizontal: true), 260, 16, 340, 296)
    }

    // MARK: Tabs

    func tabs(_ p: TopView) {
        let t = p.put(NSTabView(), 20, 16, 480, 260)
        for name in ["First", "Second", "Third"] {
            let page = TopView(), tab = NSTabViewItem(identifier: name.lowercased())
            tab.label = name; tab.view = page
            page.put(press("\(name) button", "\(name.lowercased())-button"), 20, 20, 160, 32)
            t.addTabViewItem(tab)
        }
        t.delegate = self
        kit.name(t, "tabs", "Donor tabs"); kit.watch(t) { [unowned t] in t.selectedTabViewItem?.label ?? "" }
    }

    // MARK: Big

    /// Exactly `count` elements below the scroll area's document: groups, each with up to 99 buttons.
    func big(_ p: TopView) {
        let columns = 9, groups = (set.count + 99) / 100
        let doc = TopView(frame: NSRect(x: 0, y: 0, width: 700, height: CGFloat(groups) * 300))
        var left = set.count
        let box = ActionBox {}   // The buttons share one target. Each press reads its own title.
        keep.append(box)
        for g in 1...groups {
            let group = doc.put(TopView(), 0, CGFloat(g - 1) * 300, 700, 296)
            kit.name(group, "group-\(g)", "Group \(g)"); group.setAccessibilityElement(true); group.setAccessibilityRole(.group)
            left -= 1
            for i in 0..<min(99, max(left, 0)) {
                let n = (g - 1) * 99 + i + 1, b = NSButton(title: "Item \(n)", target: self, action: #selector(bigPress))
                b.controlSize = .small; b.font = .systemFont(ofSize: 10)
                kit.name(b, "item-\(n)")
                group.put(b, CGFloat(i % columns) * 76 + 4, CGFloat(i / columns) * 26 + 4, 74, 22)
            }
            left -= min(99, max(left, 0))
        }
        let area = p.put(scroller(doc, "big", "Big area", vertical: true, horizontal: false), 10, 10, p.bounds.width - 20, p.bounds.height - 20)
        area.autoresizingMask = [.width, .height]
    }

    @objc private func bigPress(_ b: NSButton) { if let id = kit.id(of: b) { kit.control("press", id, b.window) } }

    // MARK: Labels

    func labels(_ p: TopView) {
        for (i, (id, title)) in labelTitles.enumerated() {
            p.put(press(title, id), i % 2 == 0 ? 20 : 270, CGFloat(i / 2) * 40 + 16, 240, 32)
        }
        let y = CGFloat((labelTitles.count + 1) / 2) * 40 + 24
        let field = p.put(NSTextField(string: "מד״א"), 20, y, 240, 24)
        field.userInterfaceLayoutDirection = .rightToLeft; field.baseWritingDirection = .rightToLeft; field.alignment = .right
        kit.name(field, "rtl-field", "שם התורם"); field.delegate = self
        kit.watch(field) { [unowned field] in field.currentEditor()?.string ?? field.stringValue }; kit.onAction(field)
        let check = p.put(NSButton(checkboxWithTitle: "موافق", target: nil, action: nil), 270, y, 240, 22)
        check.userInterfaceLayoutDirection = .rightToLeft
        kit.name(check, "rtl-check"); kit.watch(check) { [unowned check] in check.state == .on }; kit.onAction(check)
        let slider = p.put(NSSlider(value: 25, minValue: 0, maxValue: 100, target: nil, action: nil), 20, y + 36, 240, 24)
        slider.userInterfaceLayoutDirection = .rightToLeft
        kit.name(slider, "rtl-slider", "كمية الدم"); kit.watch(slider) { [unowned slider] in slider.doubleValue }; kit.onAction(slider)
        let advice = p.put(NSTextView(), 270, y + 36, 240, 24)
        let words = NSMutableAttributedString(string: "Clinic near you", attributes: [.font: NSFont.systemFont(ofSize: 13)])
        words.addAttribute(.link, value: URL(string: "donor://clinic")!, range: NSRange(location: 0, length: 6))
        advice.textStorage?.setAttributedString(words)
        advice.isEditable = false; advice.delegate = self
        kit.name(advice, "advice", "Advice")
    }
}

extension Stage {
    // MARK: Changes

    /// Things that are not the same when a driver looks again.
    func changes(_ p: TopView) {
        let door = p.put(press("Open the fridge", "door"), 20, 16, 160, 32)
        kit.onAction(door, "press") { [weak door] in door?.title = door?.title == "Open the fridge" ? "Close the fridge" : "Open the fridge" }
        p.put(press("Still", "still"), 190, 16, 120, 32)
        let blinker = p.put(Blinker(), 20, 64, 240, 120)
        kit.name(blinker, "blinker", "Blinker"); blinker.setAccessibilityElement(true); blinker.setAccessibilityRole(.group)
    }
}

/// A box whose middle never looks the same: its 16 fields show the number of the picture in black and white, a new one every
/// 30 ms. A color alone would come back, and a guard that compares shades of gray would take it for the old picture.
final class Blinker: NSView {
    private var steps = 0
    override func viewDidMoveToWindow() {
        let timer = Timer(timeInterval: 0.03, repeats: true) { [weak self] t in
            guard let self, self.window != nil else { t.invalidate(); return }
            self.steps += 1; self.needsDisplay = true
        }
        if window != nil { RunLoop.main.add(timer, forMode: .common) }
    }
    override func draw(_ dirty: NSRect) {
        NSColor.white.setFill(); bounds.fill(); NSColor.black.setFill()
        for i in 0..<16 where steps >> i & 1 == 1 { NSRect(x: 80 + i % 4 * 20, y: 20 + i / 4 * 20, width: 20, height: 20).fill() }
    }
}

let labelTitles: [(String, String)] = [
    ("arabic", "تبرع بالدم"), ("hebrew", "תרומת דם"), ("mixed", "Type O דם 7"), ("japanese", "献血する"),
    ("emoji", "🩸 Donate 🩸"), ("joined-emoji", "👩🏽‍⚕️ Nurse"), ("flag", "🇧🇷 Brazil"),
    ("combining", "Cafe\u{301}"), ("quotes", "Say \"yes\" \\ no"), ("two-lines", "Line one\nLine two"),
    ("long", String(repeating: "Very long label ", count: 16) + "end"), ("spaces", "  Spaces  "),
]

func dayText(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyyy-MM-dd"
    return f.string(from: d)
}

extension Stage: NSTextFieldDelegate, NSTextViewDelegate, NSComboBoxDelegate, NSTabViewDelegate {
    func controlTextDidChange(_ n: Notification) { kit.look() }
    func textDidChange(_ n: Notification) { kit.look() }
    func textView(_ v: NSTextView, clickedOnLink link: Any, at index: Int) -> Bool {
        kit.control("press", kit.id(of: v) ?? "", v.window, "\(link)"); return true
    }
    func comboBoxSelectionDidChange(_ n: Notification) { DispatchQueue.main.async { Kit.shared.look() } }
    func tabView(_ t: NSTabView, didSelect i: NSTabViewItem?) { kit.look(); kit.notePlaces(t.window) }

    /// The end of an edit: only now does the app take the value of "Unit number".
    func controlTextDidEndEditing(_ n: Notification) {
        guard let f = n.object as? NSTextField, let id = kit.id(of: f) else { return }
        kit.look()
        kit.control("commit", id, f.window, f.stringValue, Fields([("reason", endReason(n))]))
        committed[id]?(f.stringValue); kit.look()
    }
    func textDidEndEditing(_ n: Notification) {
        guard let t = n.object as? NSTextView, let id = kit.id(of: t) else { return }
        kit.look(); kit.control("commit", id, t.window, t.string, Fields([("reason", endReason(n))]))
    }
}

/// Why an edit ended: the key that ended it, or "other" for a click or a lost focus.
func endReason(_ n: Notification) -> String {
    switch n.userInfo?["NSTextMovement"] as? Int {
    case NSTextMovement.return.rawValue: return "return"
    case NSTextMovement.tab.rawValue: return "tab"
    case NSTextMovement.backtab.rawValue: return "backtab"
    case NSTextMovement.cancel.rawValue: return "cancel"
    default: return "other"
    }
}

/// Shows its button only while the pointer is inside, or while accessibility asks for the alternate view.
final class HoverBox: TopView, NSViewToolTipOwner {
    var button: NSButton!
    // A tooltip of a rectangle is in no accessibility attribute, so only a pointer that rests there shows it.
    func view(_ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint, userData data: UnsafeMutableRawPointer?) -> String {
        Kit.shared.control("tooltip", "hover-box", window, true)
        return "Shelf B-17"
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
        removeAllToolTips()
        addToolTip(bounds, owner: self, userData: nil)
    }
    private func reveal(_ on: Bool, _ event: String) {
        button.isHidden = !on
        Kit.shared.control(event, "hover-box", window, on)
    }
    override func mouseEntered(with e: NSEvent) { reveal(true, "enter") }
    override func mouseExited(with e: NSEvent) { reveal(false, "leave") }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityPerformShowAlternateUI() -> Bool { reveal(true, "show_alternate"); return true }
    override func accessibilityPerformShowDefaultUI() -> Bool { reveal(false, "show_default"); return true }
    override func draw(_ r: NSRect) {
        NSColor.systemRed.withAlphaComponent(0.15).setFill(); bounds.fill()
        ("Hover box" as NSString).draw(at: NSPoint(x: 8, y: 6), withAttributes: [.foregroundColor: NSColor.labelColor])
    }
}

/// A box with a context menu.
final class ContextBox: TopView {
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityPerformShowMenu() -> Bool {
        // The menu keeps the main thread until it closes, so the answer goes out first.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            menu?.popUp(positioning: nil, at: NSPoint(x: 20, y: 30), in: self)
        }
        return true
    }
    override func draw(_ r: NSRect) {
        NSColor.systemBlue.withAlphaComponent(0.15).setFill(); bounds.fill()
        ("Context box" as NSString).draw(at: NSPoint(x: 8, y: 6), withAttributes: [.foregroundColor: NSColor.labelColor])
    }
}
