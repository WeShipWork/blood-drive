// What only the tests of agent_display need: a window that goes to a display as soon as one comes.
import AppKit

extension Donor {
    func followDisplays() {
        guard let place = set.follow else { return }
        let known = Set(NSScreen.screens.map(displayID))
        var settled: DispatchWorkItem?
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [window] _ in
            // While a display comes, macOS changes the layout more than once. Wait for the last change.
            settled?.cancel()
            settled = DispatchWorkItem {
                guard let window, let screen = NSScreen.screens.first(where: { !known.contains(displayID($0)) }), window.screen != screen else { return }
                window.setFrameOrigin(NSPoint(x: screen.frame.minX + place.0, y: screen.frame.maxY - place.1 - window.frame.height))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: settled!)
        }
    }
}

func displayID(_ s: NSScreen) -> UInt32 { (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32) ?? 0 }
