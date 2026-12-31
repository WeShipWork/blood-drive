// The letter page: a text that is longer than one reply, a button that turns into another one, and a panel that floats.
import AppKit

/// About 13,000 letters. The word ZEBRA77 stands once, near the end.
let letterText = (1...130).map { "Line \($0) of the letter: dear donor, thank you for the blood that you gave, and for the tea.\($0 == 120 ? " The code is ZEBRA77." : "")" }.joined(separator: "\n")

extension Stage {
    func letter(_ p: TopView) {
        let area = NSTextView.scrollableTextView(), text = area.documentView as! NSTextView
        p.put(area, 20, 60, 480, 200)
        text.isRichText = false; text.font = .systemFont(ofSize: 13); text.string = letterText; text.delegate = self
        kit.name(text, "letter", "Letter"); kit.watch(text) { [unowned text] in text.string }

        // The size and the place stay, so only the pixels of the title tell the two apart.
        let choice = p.put(press("Allow", "choice"), 190, 16, 160, 32)
        p.put(press("Swap later", "swap-later") { [unowned self, unowned choice] in
            DispatchQueue.main.asyncAfter(deadline: .now() + set.delay) { [weak self, weak choice] in
                guard let self, let choice, choice.window != nil else { return }
                choice.title = "Erase"
                kit.control("appear", "choice", choice.window)
            }
        }, 20, 16, 160, 32)
        p.put(press("Open inks", "open-inks") { [unowned self] in openInks() }, 360, 16, 140, 32)
        p.put(press("Show news", "show-news") { [unowned self] in showNews() }, 20, 270, 160, 32)
    }

    /// A bubble that draws its text and tells accessibility nothing, as "update available" in LibreOffice.
    func showNews() {
        guard news == nil else { return }
        let w = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: true)
        w.isReleasedWhenClosed = false; w.contentView = Bubble()
        w.setFrame(appKitFrame(at: (set.at.0 + 300, set.at.1 + 400), size: (180, 60), screenHeight: screenHeight()), display: false)
        news = w; w.orderFront(nil); WindowNotes.shared.opened(w)
    }

    /// A panel over all normal windows, as the palettes of a paint program. It stays when another app is in front.
    func openInks() {
        guard inks == nil else { return }
        let w = makeInks(); inks = w
        w.orderFront(nil); WindowNotes.shared.opened(w); kit.notePlaces(w)
    }

    func makeInks() -> NSPanel {
        let w = NSPanel(contentRect: .zero, styleMask: [.titled, .closable, .utilityWindow, .nonactivatingPanel], backing: .buffered, defer: true)
        w.title = "Inks"; w.isReleasedWhenClosed = false; w.isFloatingPanel = true; w.hidesOnDeactivate = false; w.becomesKeyOnlyIfNeeded = true
        w.setFrame(appKitFrame(at: (set.at.0 + 40, set.at.1 + 380), size: (240, 160), screenHeight: screenHeight()), display: false)
        let v = TopView(frame: w.contentLayoutRect); w.contentView = v
        v.put(press("Red ink", "red-ink"), 20, 16, 140, 32)
        return w
    }
}

final class Bubble: NSView {
    override func draw(_ r: NSRect) { NSColor.white.setFill(); r.fill(); ("A new version is here." as NSString).draw(at: NSPoint(x: 12, y: 22)) }
    override func isAccessibilityElement() -> Bool { false }
}
