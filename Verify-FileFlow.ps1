# Verify-FileFlow.ps1
$ErrorActionPreference = "Stop"
Write-Host "--- Starting Verification ---" -ForegroundColor Cyan

# 1. Config Load
$configPath = "$PSScriptRoot\config.json"
if (Test-Path $configPath) {
    Write-Host "[OK] Config found." -ForegroundColor Green
    $config = Get-Content $configPath | ConvertFrom-Json
}
else {
    Write-Error "Config not found!"
}

# 2. Module Import
$utilsPath = "$PSScriptRoot\engine\Utils.psm1"
if (Test-Path $utilsPath) {
    Import-Module $utilsPath -Force
    Write-Host "[OK] Utils module imported." -ForegroundColor Green
}
else {
    Write-Error "Utils.psm1 not found!"
}

# 3. Notification Test
Write-Host "Testing Notification..."
try {
    Show-Notification -Title "Verification" -Message "This is a test from user verification."
    Write-Host "[OK] Notification command executed (Check Toast)." -ForegroundColor Green
}
catch {
    Write-Error "Notification failed: $_"
}

# 4. Dependency Re-Check
if (Get-Command "ocrmypdf" -ErrorAction SilentlyContinue) {
    Write-Host "[OK] ocrmypdf found." -ForegroundColor Green
}
else {
    Write-Warning "ocrmypdf NOT found (Install might be pending)."
}

if (Get-Command "python" -ErrorAction SilentlyContinue) {
    Write-Host "[OK] Python found." -ForegroundColor Green
}
else {
    Write-Error "Python NOT found."
}

Write-Host "--- Verification Complete ---" -ForegroundColor Cyan
