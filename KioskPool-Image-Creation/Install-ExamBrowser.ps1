# Install-ExamBrowser.ps1
# Silently installs an exam client that bundles Safe Exam Browser (SEB) on the image builder.
# Run in an elevated (Administrator) PowerShell. Log files are written to C:\Temp.
#
# How it works (from the installer log and the vendor's shortcut script):
#  - The exam client's installer (Inno Setup) copies its files, then launches the SEB setup
#    with no silent option and waits for it, then runs a shortcut script
#    (which only makes a Desktop shortcut and waits up to ~2 minutes for SEB to appear).
#  - So this script starts the exam client silently, closes the SEB window it opens,
#    and installs SEB silently itself right away. The exam client then finishes on its own.

param(
    [string]$ClientInstaller = "$env:USERPROFILE\Downloads\exam-client-setup.exe",  # vendor installer
    [string]$ClientDir       = 'C:\Program Files (x86)\Exam Client',              # where it unpacks the SEB bundle
    [string]$ClientName      = 'Exam Client',                                     # DisplayName in the Uninstall registry
    [string]$SebBundle       = 'SEB_3.7.0.682_SetupBundle'
)

$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Path C:\Temp -Force | Out-Null
$sebExe = 'C:\Program Files (x86)\SafeExamBrowser\Application\SafeExamBrowser.exe'

if (-not (Test-Path $ClientInstaller)) { throw "Installer not found: $ClientInstaller" }

Write-Host '1/4 Starting the exam client installer silently...'
$c = Start-Process -FilePath $ClientInstaller -PassThru -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', '/LOG=C:\Temp\exam-client-install.log'
$null = $c.Handle   # keeps the exit code available after the process ends

Write-Host '2/4 Waiting for the SEB setup window to start, then closing it...'
$deadline = (Get-Date).AddMinutes(5)
while ((Get-Date) -lt $deadline -and -not (Get-Process -Name $SebBundle -ErrorAction SilentlyContinue)) {
    Start-Sleep -Seconds 2
}
Start-Sleep -Seconds 3
Get-Process -Name $SebBundle -ErrorAction SilentlyContinue | Stop-Process -Force

Write-Host '3/4 Installing Safe Exam Browser silently...'
$s = Start-Process -FilePath "$ClientDir\$SebBundle.exe" -Wait -PassThru -ArgumentList '/quiet', '/norestart', '/log', 'C:\Temp\seb-install.log'

Write-Host '4/4 Waiting for the exam client installer to finish and checking the result...'
if (-not $c.WaitForExit(240000)) { Write-Warning 'Exam client installer still running after 4 minutes.' }

$apps = Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*, HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\* |
    Where-Object { $_.DisplayName -match "$([regex]::Escape($ClientName))|Safe Exam" } |
    Select-Object DisplayName

''
"Exam client exit code: $($c.ExitCode)"
"SEB exit code:         $($s.ExitCode)   (0 or 3010 = success)"
$apps | Format-Table -AutoSize
"SafeExamBrowser.exe found: $(Test-Path $sebExe)"
