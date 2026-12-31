// Unit tests of the native apps. They build every page in memory and call the controls directly.
// No window is ever shown, nothing takes the focus, and no event is posted to the system.
// Usage: unit APPS_DIR WORK_DIR [PICTURES_DIR]
import AppKit

let appsDir = CommandLine.arguments[1], work = CommandLine.arguments[2]
let pictures = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : nil
let app = LoggedApplication.shared
// A plain program has no Dock icon and can never become the front app.
app.setActivationPolicy(.prohibited)
lightLook(app)
UserDefaults.standard.setVolatileDomain(["AppleLanguages": ["en"], "NSQuitAlwaysKeepsWindows": false], forName: UserDefaults.argumentDomain)
let reader = Reader(work + "/unit.log")
log = EventLog(path: reader.path, app: "Unit")

testPlain()
testInput()
testPages()
testLists()
testCover()
testReadme()
testWeb()
testLogNames()

check("no window was shown", app.windows.filter(\.isVisible).map(\.title), [])
print("passed=\(passed) failed=\(failed)")
exit(failed == 0 ? 0 : 1)
