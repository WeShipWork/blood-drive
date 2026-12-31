# desk.ps1 SCRIPT [SECONDS] [WORDS]: runs a script of PowerShell on the desktop that the screen shows, and tells its output while it runs
# and its exit status. WORDS is one text that begins with "=", because PowerShell takes one that begins with "-" for an option.
# A program that ssh starts lives in a session without a screen. A scheduled task starts in the session of the person, with the rights
# that a program has there which nobody started as an administrator. conhost keeps it without a window, which would come to the front.
param([string]$Script, [int]$Seconds = 600, [string]$Words = '')
$ErrorActionPreference = 'Stop'
$name = 'blood-drive-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
$folder = Join-Path $env:TEMP $name
New-Item -ItemType Directory $folder | Out-Null
$trimmed = $Words.TrimStart('=').Replace("'", "''")
$inner = "& { `$ProgressPreference = 'SilentlyContinue'; Set-Location C:\drive; `$global:LASTEXITCODE = 0; [Console]::OutputEncoding = [Text.Encoding]::UTF8; `$a = @('$trimmed' -split ' ' | Where-Object { `$_ }); & '$Script' @a *>&1 | Out-File -Encoding utf8 -Width 4000 '$folder\out.txt'; Set-Content '$folder\code.txt' `$global:LASTEXITCODE }"
$word = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($inner))
$action = New-ScheduledTaskAction -Execute 'C:\Windows\System32\conhost.exe' -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -EncodedCommand $word"
$who = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Limited
$how = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -Priority 4 -ExecutionTimeLimit (New-TimeSpan -Seconds $Seconds)
Register-ScheduledTask -TaskName $name -Action $action -Principal $who -Settings $how | Out-Null
$code = 124
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$script:at = 0
function Show-News {
    if (-not (Test-Path "$folder\out.txt")) { return }
    $file = [IO.File]::Open("$folder\out.txt", 'Open', 'Read', 'ReadWrite')
    try {
        [void]$file.Seek($script:at, 'Begin')
        $room = New-Object byte[] ($file.Length - $script:at)
        $n = $file.Read($room, 0, $room.Length)
        # Only whole lines, so that no letter breaks in two.
        $end = [Array]::LastIndexOf($room, [byte]10, [Math]::Max($n - 1, 0)) + 1
        if ($n -and $end) { [Console]::Out.Write([Text.Encoding]::UTF8.GetString($room, 0, $end).TrimStart([char]0xFEFF)); [Console]::Out.Flush(); $script:at += $end }
    } finally { $file.Close() }
}
try {
    Start-ScheduledTask -TaskName $name
    $end = (Get-Date).AddSeconds($Seconds)
    while (-not (Test-Path "$folder\code.txt") -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 100; Show-News }
    if (Test-Path "$folder\code.txt") { Start-Sleep -Milliseconds 50; $code = [int](Get-Content "$folder\code.txt") } else { "no end after $Seconds seconds" }
    Show-News
} finally {
    Unregister-ScheduledTask -TaskName $name -Confirm:$false
    Remove-Item -Recurse -Force $folder -ErrorAction SilentlyContinue
}
exit $code
