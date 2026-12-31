# What the tests need beside Windows: Electron for the test app of tests/apps/electron, and Cua Driver to compare
# with. A file with another content stops the setup. Edge, which belongs to Windows, plays the cases of Chromium.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$folder = 'C:\tools'
New-Item -ItemType Directory -Force $folder | Out-Null

function Get-Checked($address, $sum) {
    $file = Join-Path $folder ($address -split '/')[-1]
    for ($try = 1; $try -le 5 -and -not (Test-Path $file); $try++) {
        try { Invoke-WebRequest -UseBasicParsing $address -OutFile "$file.part"; Move-Item "$file.part" $file } catch { "try ${try}: $_"; Start-Sleep -Seconds 10 }
    }
    if ((Get-FileHash $file -Algorithm SHA256).Hash -ne $sum) { Remove-Item $file; throw "$address has another content" }
    $file
}

$electron = Get-Checked 'https://github.com/electron/electron/releases/download/v45.8.2/electron-v45.8.2-win32-x64.zip' '995589212d0daceb6e37e828dcc565765c343aba9bf2b7acbc4f912c8b1be3b3'
if (-not (Test-Path "$folder\electron\electron.exe")) {
    Expand-Archive $electron "$folder\electron"
    Remove-Item "$folder\electron\resources\default_app.asar"
}
$cua = Get-Checked 'https://github.com/trycua/cua/releases/download/cua-driver-rs-v0.90.0/cua-driver-rs-0.90.0-windows-x86_64.zip' 'b0b3d74f2e2f9fb78c66342394f84eff0ae35dd95bf5ac2df2e4574db2e13088'
# A machine that holds another version gets this one, when this script runs there again.
if (-not (Test-Path "$folder\cua\cua-driver-rs-0.90.0-windows-x86_64")) {
    if (Test-Path "$folder\cua") { Remove-Item -Recurse -Force "$folder\cua" }
    Expand-Archive $cua "$folder\cua"
}
# The worker of the vision add-on of Cua Driver needs the C++ runtime of Visual Studio, which a new Windows does not have. Without it the
# worker ends with the status 0xC0000135 before it reads a picture, and Cua Driver answers `worker_crashed`.
$runtime = Get-Checked 'https://download.visualstudio.microsoft.com/download/pr/ced55bd0-7b56-4221-832d-ba87f2f40e8c/CC0FF0EB1DC3F5188AE6300FAEF32BF5BEEBA4BDD6E8E445A9184072096B713B/VC_redist.x64.exe' 'cc0ff0eb1dc3f5188ae6300faef32bf5beeba4bdd6e8e445a9184072096b713b'
if (-not (Test-Path "$env:SystemRoot\System32\vcruntime140.dll")) {
    Start-Process -Wait $runtime -ArgumentList '/install /quiet /norestart'
    if (-not (Test-Path "$env:SystemRoot\System32\vcruntime140.dll")) { throw 'the C++ runtime did not install' }
}
# The vision add-on of Cua Driver, so that both drivers have one for parse_visual_regions. `cua-driver perception install` loads the same
# archive and checks it against a signed list. Here the sum is pinned as for each other file, and Cua Driver installs the file that has it.
# The add-on lies in the home of the user who runs this script, so run it as the user of the tests.
$sum = '6709579aa3f938e8200c0a51b1abe450d4fda51b09e97517e0cb4c272b5bff37'
$sight = Get-Checked 'https://github.com/trycua/cua/releases/download/cua-perception-v0.2.1/cua-perception-0.2.1-x86_64-pc-windows-msvc.tar.gz' $sum
$driver = "$folder\cua\cua-driver-rs-0.90.0-windows-x86_64\cua-driver.exe"
# What Cua Driver writes to standard error is no error of this script.
$ErrorActionPreference = 'Continue'
if ("$(& $driver perception status --json 2>$null)" -notmatch $sum) {
    & $driver perception install --local $sight
    if ($LASTEXITCODE) { throw 'Cua Driver did not install its vision add-on' }
}
