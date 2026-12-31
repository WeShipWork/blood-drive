import AppKit

let (flags, at, size) = orExit { () -> (Flags, (Double, Double), (Double, Double)) in
    let f = try Flags(Array(CommandLine.arguments.dropFirst()), values: coverValues, switches: coverSwitches)
    return (f, try f.pair("at", (180, 130)), try f.pair("size", (800, 640)))
}
let app = LoggedApplication.shared
prepare(app, log: flags.text("log", "/tmp/blood-drive-cover.log"), title: flags.text("title", "Cover"))
let cover = Cover(title: flags.text("title", "Cover"), at: at, size: size, quiet: flags.has("quiet"))
app.delegate = cover
app.run()
