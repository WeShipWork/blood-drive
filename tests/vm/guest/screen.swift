import CoreGraphics
import Foundation
// screen W H: gives the main display W by H points with one pixel for each point, and waits until the desktop has it.
// It prints a line only when it changed the display.
let a = CommandLine.arguments
guard a.count == 3, let w = Int(a[1]), let h = Int(a[2]) else { print("screen W H"); exit(2) }
let d = CGMainDisplayID()
let now = CGDisplayCopyDisplayMode(d)!
if now.width == w && now.height == h && now.pixelWidth == w { exit(0) }
let all = CGDisplayCopyAllDisplayModes(d, [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary) as! [CGDisplayMode]
guard let m = all.first(where: { $0.width == w && $0.height == h && $0.pixelWidth == w }) else { print("the display has no mode \(w) by \(h) with one pixel for each point"); exit(1) }
var c: CGDisplayConfigRef?
CGBeginDisplayConfiguration(&c)
CGConfigureDisplayWithDisplayMode(c, d, m, nil)
let e = CGCompleteDisplayConfiguration(c, .permanently)
if e != .success { print("the display refused the mode: error \(e.rawValue)"); exit(1) }
print("the display had \(now.width) by \(now.height) points with \(now.pixelWidth / max(now.width, 1)) pixels for each, and has \(w) by \(h) with one now")
sleep(2)
