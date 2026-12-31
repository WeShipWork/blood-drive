// What only the tests of launch_app need: the environment that the app got, and an app that pushes itself to the front.
import AppKit

/// The two ways to the front that macOS 26 lets through after a start in the background.
let pushes = ["none", "window", "app"]

extension Donor {
    func noteEnvironment() {
        guard !set.tell.isEmpty else { return }
        let all = ProcessInfo.processInfo.environment
        log.note("app", "environment", Fields(set.tell.map { ($0, all[$0]) }))
    }

    func pushLater() {
        guard set.push != "none" else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + set.delay) { [self] in
            log.note("app", "page", Fields([("pushes", set.push)]))
            if set.push == "window" { window.orderFrontRegardless(); return }
            typealias Ask = @convention(c) (UnsafeRawPointer, UInt32, UInt32) -> Int32
            let sky = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
            guard let found = dlsym(sky, "_SLPSSetFrontProcessWithOptions") else { return }
            let me: [UInt32] = [0, 2]   // kCurrentProcess
            _ = unsafeBitCast(found, to: Ask.self)(me, 0, 0x200)
        }
    }
}

/// A window that goes to the Dock only after a wait, as the window of a busy app does. It can also leave the keyboard to the
/// other windows of the app, as a palette does.
final class LeavingWindow: NSWindow {
    var wait = 0.0, takesKeys = true
    override var canBecomeKey: Bool { takesKeys && super.canBecomeKey }
    override var canBecomeMain: Bool { takesKeys && super.canBecomeMain }
    override func performMiniaturize(_ sender: Any?) {
        guard wait > 0 else { super.performMiniaturize(sender); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [self] in miniaturize(sender) }
    }
}
