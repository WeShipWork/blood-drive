import AppKit

let (flags, at, size, url) = orExit { () -> (Flags, (Double, Double), (Double, Double), URL) in
    let f = try Flags(Array(CommandLine.arguments.dropFirst()), values: commonValues.union(["url"]), switches: ["activate"])
    let raw = f.text("url", "http://127.0.0.1:8765/?app=Donor%20WebKit")
    guard let url = URL(string: raw), let scheme = url.scheme, ["http", "https", "file"].contains(scheme) else { throw FlagError(message: "--url is not a web address: \(raw)") }
    return (f, try f.pair("at", (200, 150)), try f.pair("size", (900, 700)), url)
}
let app = LoggedApplication.shared
prepare(app, log: flags.text("log", "/tmp/blood-drive-webkit.log"), title: flags.text("title", "Donor WebKit"))
let host = WebHost(url: url, title: flags.text("title", "Donor WebKit"), at: at, size: size, activate: flags.has("activate"))
app.delegate = host
app.run()
