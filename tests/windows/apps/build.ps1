# build.ps1 [FOLDER]: makes donor.exe, cover.exe, board.exe, donor-old.exe, eye.exe, wpf.exe and a link to the first with the compiler that belongs to Windows. It knows C# 5 and nothing newer.
param([string]$Out = 'C:\drive\apps')
$ErrorActionPreference = 'Stop'
$compiler = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
New-Item -ItemType Directory -Force $Out | Out-Null
$shared = 'log.cs', 'native.cs', 'kit.cs'
$donor = $shared + 'donor.cs', 'pages.cs', 'lists.cs', 'canvas.cs', 'dialogs.cs', 'menus.cs'
# An app of the time before dense displays: Windows draws it at 96 dots for each inch and makes the picture larger.
$old = Join-Path $Out 'old.manifest'
(Get-Content -Raw (Join-Path $PSScriptRoot 'app.manifest')).Replace('true/pm', 'false').Replace('PerMonitorV2', 'unaware') | Set-Content -Encoding UTF8 $old
$apps = [ordered]@{ donor = $donor; 'donor-old' = $donor; cover = $shared + 'cover.cs'; board = @('board.cs'); eye = @('eye.cs'); wpf = 'log.cs', 'wpf.cs' }
$wpf = 'WPF\PresentationFramework.dll', 'WPF\PresentationCore.dll', 'WPF\WindowsBase.dll', 'System.Xaml.dll' | ForEach-Object { "/reference:$(Join-Path (Split-Path $compiler) $_)" }
foreach ($app in $apps.Keys) {
    $sources = $apps[$app] | ForEach-Object { Join-Path $PSScriptRoot $_ }
    $kit = if ($app -eq 'wpf') { $wpf } else { '/reference:System.Windows.Forms.dll', '/reference:System.Drawing.dll' }
    & $compiler /nologo /target:winexe /platform:x64 /optimize+ /warn:4 /warnaserror+ /codepage:65001 `
        "/win32manifest:$(if ($app -eq 'donor-old') { $old } else { Join-Path $PSScriptRoot 'app.manifest' })" "/out:$(Join-Path $Out "$app.exe")" `
        $kit /reference:System.Core.dll /reference:System.Web.Extensions.dll $sources
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
# A link to the test app, as the desktop of a person has them.
$link = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path $Out 'Donor.lnk'))
$link.TargetPath = Join-Path $Out 'donor.exe'
$link.Save()
