// Stands for an app that copies, in the ways that make a reader of the clipboard fail.
//   copier marks GAP PAUSE    copies a password again and again: empties the clipboard, sets the text, waits GAP
//                             milliseconds, sets the mark of a secret, waits PAUSE milliseconds
//   copier declares GAP PAUSE the same, but names both types first and fills them after that
//   copier late SECONDS       promises a text, and gives it only after SECONDS
import AppKit

let board = NSPasteboard.general
let mark = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
let args = CommandLine.arguments
func rest(_ ms: String) { if let n = UInt32(ms), n > 0 { usleep(n * 1000) } }

final class Late: NSObject, NSPasteboardTypeOwner {
    func pasteboard(_ sender: NSPasteboard, provideDataForType type: NSPasteboard.PasteboardType) {
        Thread.sleep(forTimeInterval: Double(args[2])!)
        sender.setString("late text", forType: type)
    }
}

switch args.count > (args.contains("late") ? 2 : 3) ? args[1] : "" {
case "marks":
    while true {
        board.clearContents()
        board.setString("hunter2-secret", forType: .string)
        rest(args[2])
        board.setString("", forType: mark)
        rest(args[3])
    }
case "declares":
    while true {
        board.declareTypes([.string, mark], owner: nil)
        board.setString("hunter2-secret", forType: .string)
        rest(args[2])
        board.setString("", forType: mark)
        rest(args[3])
    }
case "late":
    let owner = Late()
    board.declareTypes([.string], owner: owner)
    print("ready")
    fflush(stdout)
    RunLoop.current.run()
default: exit(2)
}
