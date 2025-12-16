<#
.SYNOPSIS
  FileFlow Pro - Official Installer
  Sets up directories, checks dependencies, and registers the background service.
#>

$ErrorActionPreference = "Stop"
$scriptPath = $PSScriptRoot
$proDir = $scriptPath 
$engine = Join-Path $proDir "engine\Start-Service.ps1"

Write-Host "============================" -ForegroundColor Cyan
Write-Host "   FileFlow Pro Installer   " -ForegroundColor Cyan
Write-Host "============================" -ForegroundColor Cyan

# 1. Dependency Check
Write-Host "[*] Checking Dependencies..."
if (-not (Get-Command "python" -ErrorAction SilentlyContinue)) {
    Write-Warning "Python NOT found. PDF->DOCX conversion will fail."
    Write-Warning "Please install Python and add to PATH."
}
else { Write-Host "   [+] Python found." -ForegroundColor Green }

if (-not (Get-Command "ocrmypdf" -ErrorAction SilentlyContinue)) {
    Write-Warning "ocrmypdf NOT found. Images->PDF will fail."
    Write-Warning "Install via: pip install ocrmypdf"
}
else { Write-Host "   [+] ocrmypdf found." -ForegroundColor Green }

# Check LibreOffice (Generic check logic)
$loPath = "C:\Program Files\LibreOffice\program\soffice.exe"
if (-not (Test-Path $loPath)) {
    Write-Warning "LibreOffice NOT found at default location."
    Write-Warning "Please update config.json if installed elsewhere."
}
else { Write-Host "   [+] LibreOffice found." -ForegroundColor Green }

# 2. Setup Scheduled Task
Write-Host "`n[*] Setting up Background Service (FileFlowPro)..."
$taskName = "FileFlowPro"

# Remove existing if any
Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue

$action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-WindowStyle Hidden -ExecutionPolicy Bypass -File `"$engine`""
$trigger = New-ScheduledTaskTrigger -AtLogon
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Days 365)

try {
    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Description "FileFlow Pro Background Service" | Out-Null
    Write-Host "   [+] Scheduled Task Registered Successfully." -ForegroundColor Green
    Write-Host "   [+] The service will start automatically at next login." -ForegroundColor Green
}
catch {
    Write-Error "Failed to register task. Run Installer as Admin!"
}

# 3. Desktop Shortcuts
Write-Host "`n[*] Creating Shortcuts..."
$wScript = New-Object -ComObject WScript.Shell
$desktop = [System.Environment]::GetFolderPath("Desktop")

# Shortcut to Watch Folder
$watchFolder = Join-Path $proDir "watch"
if (-not (Test-Path $watchFolder)) { New-Item -ItemType Directory -Path $watchFolder -Force | Out-Null }
$sc = $wScript.CreateShortcut((Join-Path $desktop "FileFlow Watch.lnk"))
$sc.TargetPath = $watchFolder
$sc.Save()
Write-Host "   [+] Created 'FileFlow Watch' on Desktop." -ForegroundColor Green

# Shortcut to Start Manually
$sc2 = $wScript.CreateShortcut((Join-Path $desktop "Start FileFlow Pro.lnk"))
$sc2.TargetPath = "powershell.exe"
$sc2.Arguments = "-WindowStyle Hidden -ExecutionPolicy Bypass -File `"$engine`""
$sc2.IconLocation = "shell32.dll,238" 
$sc2.Save()
Write-Host "   [+] Created 'Start FileFlow Pro' on Desktop." -ForegroundColor Green

Write-Host "`n[SUCCESS] Installation Complete!" -ForegroundColor Cyan
Write-Host "You can start it now via the Desktop shortcut or reboot." -ForegroundColor Yellow
