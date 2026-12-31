# Opens the way in for tests/windows/machine.py: the SSH server of Windows, with one key and without passwords.
$ErrorActionPreference = 'Stop'
$folder = "$env:ProgramData\ssh"
for ($try = 1; $try -le 10; $try++) {
    try {
        if ((Get-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0').State -eq 'Installed') { break }
        Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' | Out-Null
    } catch { "try ${try}: $_"; Start-Sleep -Seconds 20 }
}
# The first start of the server writes its keys and its settings.
Start-Service sshd
Set-Service -Name sshd -StartupType Automatic
# The server crashes now and then under many short connections, so Windows starts it again.
sc.exe failure sshd reset= 60 actions= restart/1000/restart/1000/restart/1000 | Out-Null
# Edge and Chrome try an empty password for Windows with each new profile. After ten wrong logins Windows locks the person out for ten minutes, and the server for SSH then closes each connection without a word.
net accounts /lockoutthreshold:0 | Out-Null
# Windows wants the keys of administrators in this one file, which nobody else may read.
Copy-Item C:\OEM\key.pub "$folder\administrators_authorized_keys" -Force
icacls "$folder\administrators_authorized_keys" /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' | Out-Null
$settings = Get-Content "$folder\sshd_config" | Where-Object { $_ -notmatch '^\s*#?\s*PasswordAuthentication' }
Set-Content "$folder\sshd_config" (@('PasswordAuthentication no') + $settings)
if (-not (Get-NetFirewallRule -Name 'blood-drive-ssh' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'blood-drive-ssh' -DisplayName 'Blood Drive tests' -Direction Inbound -Protocol TCP -LocalPort 22 -Action Allow -Profile Any | Out-Null
}
New-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell -Value 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -PropertyType String -Force | Out-Null
Restart-Service sshd
# Packages without a signature of a store may be installed.
$unlock = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'
if (-not (Test-Path $unlock)) { New-Item $unlock | Out-Null }
Set-ItemProperty $unlock AllowDevelopmentWithoutDevLicense 1 -Type DWord
# The screen stays on and unlocked: a locked screen takes no input.
powercfg /change monitor-timeout-ac 0
powercfg /change standby-timeout-ac 0
& C:\OEM\tools.ps1
# The container switches the question for an administrator off, and then each program has all rights. A normal Windows asks.
$policy = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
Set-ItemProperty $policy EnableLUA 1
Set-ItemProperty $policy ConsentPromptBehaviorAdmin 5
Set-ItemProperty $policy PromptOnSecureDesktop 1
Set-Content C:\OEM\ready.txt (Get-Date -Format o)
# The rights change with the next start. machine.py waits for it.
Restart-Computer -Force
