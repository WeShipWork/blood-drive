import AppKit

let (flags, settings) = orExit { () -> (Flags, Settings) in
    let f = try Flags(Array(CommandLine.arguments.dropFirst()), values: donorValues, switches: donorSwitches)
    return (f, try Settings(f))
}
let app = LoggedApplication.shared
prepare(app, log: flags.text("log", "/tmp/blood-drive-donor.log"), title: settings.title)
let donor = Donor(settings)
app.delegate = donor
app.run()
