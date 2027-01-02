# Installs Blood Drive @VERSION@ on this computer with Windows, or updates it. It needs no rights of an administrator.
#
#   powershell -c "irm @PLACE@/install.ps1 | iex"
#   powershell -c "& ([scriptblock]::Create((irm @PLACE@/install.ps1))) -Uninstall"
#
# It writes only these places:
#   %LOCALAPPDATA%\Programs\blood-drive   the program, one file, and LICENSES.txt with the licenses of what is inside
#   your own variable Path                one entry with that folder, so that new terminals know the command blood-drive
#   your own list of programs that start when you log in (HKCU\Software\Microsoft\Windows\CurrentVersion\Run)
#                                         one entry, Blood Drive
#
# Options, in the place of -Uninstall:
#   -Uninstall       removes all of this, and keeps your settings
#   -Purge           with -Uninstall: removes your settings and your limits too, in %LOCALAPPDATA%\Blood Drive
#   -NoAutostart     does not start it when you log in
#   -NoModifyPath    does not change your Path
#   -NoConnect       skips the interactive MCP client setup prompt
# The variable BLOOD_DRIVE_DOWNLOADS=ADDRESS loads the archive from a mirror. The hash below must fit all the same.

# The brackets around everything keep the names in here out of your terminal, and a script that arrived only in part does nothing.
& {
    param([switch]$Uninstall, [switch]$Purge, [switch]$NoAutostart, [switch]$NoModifyPath, [switch]$NoConnect)

    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'
    # With its picture of the progress, Windows PowerShell loads many times slower.
    $ProgressPreference = 'SilentlyContinue'

    $version = '@VERSION@'
    $place = '@PLACE@'
    $sha256 = '@SHA256_X64@'
    $variables = 'Environment'
    $logins = 'Software\Microsoft\Windows\CurrentVersion\Run'

    function Say([string]$words) { Write-Host $words }
    # Not "exit", which would close the terminal of the person.
    function Fail([string]$words) { throw "Blood Drive: $words" }

    # Runs the program with one word and gives what it says. Its lines on standard error are no errors of this script.
    function Ask([string]$file, [string]$word) {
        $ErrorActionPreference = 'Continue'
        ((& $file $word 2>$null) -join "`n").Trim()
    }

    # Tries again for some seconds, because Windows holds a new program while a scanner reads it, and an old one until its last process
    # ended. Says whether it worked.
    function Test-Soon([scriptblock]$step) {
        for ($try = 1; $true; $try++) {
            try { & $step; return $true } catch { if ($try -ge 50) { return $false } }
            Start-Sleep -Milliseconds 100
        }
    }

    # Ends the app with its own command, and with it the work of all agents. Says whether one ran.
    function Stop-App([string]$file) {
        try { $said = Ask $file 'stop' } catch { return $false }
        if ($LASTEXITCODE) { Say 'The app still runs, and it does not end. Log out of Windows to end it.' }
        $said -like '*stopped*'
    }

    # Puts the folder of the program in front of the person's own Path, or takes that entry away, and leaves each other letter as it is.
    # The usual call of .NET would replace names such as %USERPROFILE% in it for good. Says whether something changed.
    function Set-Path([bool]$there) {
        $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($variables)
        try {
            $has = $key.GetValueNames() -contains 'Path'
            $kind = if ($has) { $key.GetValueKind('Path') } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
            $entries = @(([string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')) -split ';')
            if ($there) {
                if ($entries | Where-Object { [Environment]::ExpandEnvironmentVariables($_).TrimEnd('\') -eq $bin }) { return $false }
                $key.SetValue('Path', ((@($bin) + $entries) -join ';'), $kind)
            } else {
                $rest = @($entries | Where-Object { $_ -ne $bin })
                if ($rest.Count -eq $entries.Count) { return $false }
                if ($rest -join ';') { $key.SetValue('Path', ($rest -join ';'), $kind) } else { $key.DeleteValue('Path') }
            }
        } finally { $key.Dispose() }
        # This name does not exist. After the call, .NET tells all programs that the variables changed, so a new terminal has the new Path.
        [Environment]::SetEnvironmentVariable('BLOOD_DRIVE_NEWS', $null, 'User')
        $true
    }

    # Writes the entry for the login, or removes it when there is none to write. Says whether something changed.
    # An agent can live where Windows has no screen: in a service or a remote shell. An app that it starts sees nothing. So the app starts
    # with the desktop, and all agents of the person find that one.
    function Set-Login([string]$line) {
        $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($logins)
        try {
            if ($line) { $key.SetValue('Blood Drive', $line); return $true }
            if ($key.GetValueNames() -notcontains 'Blood Drive') { return $false }
            $key.DeleteValue('Blood Drive')
            $true
        } finally { $key.Dispose() }
    }

    function Test-Login { [bool][Microsoft.Win32.Registry]::GetValue("HKEY_CURRENT_USER\$logins", 'Blood Drive', $null) }

    # Loads the archive, looks at its hash, unpacks it and starts the program in it once. Until here nothing changes.
    function Get-Program {
        $name = "Blood-Drive-$version-windows-x64.zip"
        $from = if ($env:BLOOD_DRIVE_DOWNLOADS) { $env:BLOOD_DRIVE_DOWNLOADS } else { $place }
        try { Invoke-WebRequest -UseBasicParsing -TimeoutSec 60 -Uri "$from/$name" -OutFile "$work\archive.zip" } catch {
            Fail "The download failed: $($_.Exception.Message) Check the network and the free space on the disk, then run this again. Nothing changed."
        }
        $file = [IO.File]::OpenRead("$work\archive.zip")
        try { $sum = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($file)).Replace('-', '') } finally { $file.Dispose() }
        if ($sum -ne $sha256) { Fail 'The archive is not the one of this release: it is cut or changed. Nothing changed.' }
        try {
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            [IO.Compression.ZipFile]::ExtractToDirectory("$work\archive.zip", "$work\new")
        } catch { Fail "The archive did not unpack: $($_.Exception.GetBaseException().Message) Nothing changed." }
        # Smart App Control and the rules of a company can refuse a program that nobody signed. Windows then says so here.
        try { $said = Ask "$work\new\blood-drive.exe" 'version' } catch { Fail "Windows does not start the new program: $($_.Exception.Message) Nothing changed." }
        if ($said -ne "blood-drive $version") { Fail 'The new program does not run on this computer. Nothing changed.' }
    }

    function Install-Program {
        $update = [IO.File]::Exists($program)
        $was = if ($update) { try { (Ask $program 'version') -replace '^blood-drive ', ', in the place of ' } catch { ', in the place of one that does not start' } }
        Say "Loading Blood Drive $version$was ..."
        Get-Program
        $ran = $false
        if ($update) {
            $ran = Stop-App $program
            # Windows lets nobody write to a program that runs, but it can get another name. An agent may start the old one again right now.
            if (-not (Test-Soon { [IO.File]::Move($program, "$work\old.exe") })) { Fail "Another program holds $program. Close your agents, then run this again. Nothing changed." }
        }
        if (-not (Test-Soon { [IO.File]::Move("$work\new\blood-drive.exe", $program) })) { Fail "Windows did not let the new program into $bin. Nothing changed." }
        [IO.File]::Copy("$work\new\LICENSES.txt", "$bin\LICENSES.txt", $true)
        Say "Blood Drive $version is in $program."
        if ($update -and (Stop-App $program)) { $ran = $true }
        if ($ran) { Say 'The old version ran, and it has stopped. Connect its agents again.' }

        # The first command starts the app without a window. The program belongs to the console, so Windows would open one for it.
        # An update leaves a login alone that the person installed without this entry.
        if ($NoAutostart) { [void](Set-Login '') } elseif (-not $update -or (Test-Login)) { [void](Set-Login "$env:SystemRoot\System32\conhost.exe --headless `"$program`" permissions") }
        # ";" ends an entry of the Path, and "%" begins a name in it.
        if (-not $NoModifyPath -and $bin -notmatch '[;%]') {
            if (Set-Path $true) { Say "Your Path has a new entry, $bin. New terminals then know the command blood-drive." }
            $other = @([Environment]::GetEnvironmentVariable('Path', 'Machine') -split ';' | Where-Object { $_ -and [IO.File]::Exists("$($_.Trim('"').TrimEnd('\'))\blood-drive.exe") })
            if ($other) { Say "Your Path finds the program in $($other[0]) first, which is another one." }
        } elseif ("$env:Path;$([Environment]::GetEnvironmentVariable('Path', 'User'))" -split ';' -notcontains $bin) { Say "Your Path did not change. Add $bin to it, and the command blood-drive works in each folder." }

        # An app that an administrator starts would reach the windows of administrators too, and one without a screen sees nothing.
        $me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
        $ready = (Get-Process -Id $PID).SessionId -ne 0 -and -not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        $works = if ($ready) { try { Ask $program 'permissions' } catch { '' } }
        if ($works) { Say $works }
        $block = '{"mcpServers": {"blood-drive": {"command": "' + $program.Replace('\', '\\') + '", "args": ["mcp"]}}}'
        Say "`nNext: connect your agent (Antigravity, Claude Code, Codex, Cursor, VS Code, Claude Desktop, OpenCode):`n     & `"$program`" connect`nOr print the exact command or JSON for each client:`n     & `"$program`" connect --print`nFor clients using mcpServers JSON (Cursor, Claude Desktop):`n     $block"
        if (-not $works) { Say "Then run this once, in a terminal on your desktop that is not one of an administrator:`n     & `"$program`" permissions" }
        Say "`nTo remove Blood Drive:`n     powershell -c `"& ([scriptblock]::Create((irm $place/install.ps1))) -Uninstall`""
    }

    function Remove-Program {
        $gone = $false
        if ([IO.File]::Exists($program)) {
            # First away with the file, then the end of its process. In the other order, an agent that calls again starts it once more.
            if (-not (Test-Soon { [IO.File]::Move($program, "$work\old.exe") })) { Fail "Another program holds $program. Close your agents, then run this again. Nothing changed." }
            [void](Stop-App "$work\old.exe")
            Say "Removed $program."
            $gone = $true
        }
        [IO.File]::Delete("$bin\LICENSES.txt")
        if (Set-Login '') { Say 'Windows does not start it at your login any more.'; $gone = $true }
        if (Set-Path $false) { Say 'Your Path has no entry for it any more.'; $gone = $true }
        if ($Purge -and [IO.Directory]::Exists($settings)) {
            if (Test-Soon { [IO.Directory]::Delete($settings, $true) }) { Say "Removed $settings." } else { Say "Another program holds a file in $settings. Close it, then delete this folder." }
            $gone = $true
        }
        if (-not $gone) { Say 'Blood Drive is not here. Nothing changed.' }
        Say 'This stays: the block in the settings of your agent.'
        if (-not $Purge -and [IO.Directory]::Exists($settings)) { Say "Your settings and limits stay too, in $settings. With -Uninstall -Purge in the place of -Uninstall, they go too." }
    }

    if ($env:OS -ne 'Windows_NT') { Fail 'This installer is for Windows. On a Mac and on Linux, install.sh of the same release does it.' }
    if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') { Fail "A rule of this computer lets PowerShell run only simple commands. Ask the person who manages it. Nothing changed." }
    if ($args) { Fail "There is no option $args. The first lines of this script list the options. Nothing changed." }
    if ($Purge -and -not $Uninstall) { Fail '-Purge goes with -Uninstall.' }
    $build = [Environment]::OSVersion.Version.Build
    # The first name is there only in a PowerShell for another processor than that of the computer.
    $chip = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    if (-not $Uninstall) {
        if ($build -lt 19041) { Fail 'Blood Drive needs Windows 10 version 2004 or newer.' }
        if ($chip -notin 'AMD64', 'ARM64') { Fail "Blood Drive runs on x64 and arm64, and this computer is $chip." }
        # Windows on ARM runs programs for x64 since Windows 11.
        if ($chip -eq 'ARM64' -and $build -lt 22000) { Fail 'On a computer with arm64, Blood Drive needs Windows 11.' }
    }

    # The program itself looks at the same name for its settings.
    $data = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { [Environment]::GetFolderPath('LocalApplicationData') }
    $bin = "$data\Programs\blood-drive"
    $program = "$bin\blood-drive.exe"
    $settings = "$data\Blood Drive"
    # A program in a folder with such a name starts no app: driver/base/one_app.blood.
    $work = "$bin\.blood-drive.$([Guid]::NewGuid().ToString('N').Substring(0, 8))"
    $turn = $null
    $installed = $false
    try {
        try {
            [void][IO.Directory]::CreateDirectory($bin)
            $turn = [IO.FileStream]::new("$bin\.installing", [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None, 1, [IO.FileOptions]::DeleteOnClose)
        } catch { Fail "$bin takes no new files, or another installation runs at this moment. Nothing changed. Windows says: $($_.Exception.GetBaseException().Message)" }
        # What an agent still held at the end of the last run.
        foreach ($old in [IO.Directory]::GetDirectories($bin, '.blood-drive.*')) {
            # An installation that ended in the middle left the only program there.
            if ([IO.File]::Exists("$old\old.exe") -and -not [IO.File]::Exists($program)) { [IO.File]::Move("$old\old.exe", $program) }
            try { [IO.Directory]::Delete($old, $true) } catch { Say "An agent still uses the old program in $old. A later run removes it." }
        }
        [void][IO.Directory]::CreateDirectory($work)
        if ($Uninstall) { Remove-Program } else { Install-Program; $installed = $true }
    } finally {
        # After an error and after Ctrl+C the old program comes back, when no new one stands in its place.
        if ($turn) {
            $aside = "$work\old.exe"
            if (-not $Uninstall -and [IO.File]::Exists($aside) -and -not [IO.File]::Exists($program)) { [void](Test-Soon { [IO.File]::Move($aside, $program) }) }
            if ($Uninstall -or [IO.File]::Exists($program) -or -not [IO.File]::Exists($aside)) {
                if ([IO.Directory]::Exists($work) -and -not (Test-Soon { [IO.Directory]::Delete($work, $true) })) { Say "An agent still uses the old program. When that agent has ended, delete $work." }
            }
            $turn.Dispose()
        }
        if ([IO.Directory]::Exists($bin) -and -not [IO.Directory]::GetFileSystemEntries($bin)) { [IO.Directory]::Delete($bin) }
    }
    if ($installed -and -not $NoConnect -and -not $env:CI -and -not $env:BLOOD_DRIVE_NO_PROMPT -and [Environment]::UserInteractive -and -not [Console]::IsOutputRedirected -and -not [Console]::IsInputRedirected) {
        Say ""
        try { & $program connect } catch { }
    }
} @args
