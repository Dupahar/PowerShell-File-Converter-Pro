<#
.SYNOPSIS
  FileFlow Pro - Main Service Engine
  "Commercial Grade" version with Toast Notifications and Log Rotation.
#>

# --- Load Utils Module ---
$utilsPath = Join-Path $PSScriptRoot "Utils.psm1"
Import-Module $utilsPath -Force

# --- Configuration ---
$configFile = Join-Path (Split-Path $MyInvocation.MyCommand.Path -Parent) "..\config.json"
if (-not (Test-Path $configFile)) {
    Write-Host "FATAL ERROR: config.json not found."
    exit 1
}
$config = Get-Content -Raw -Path $configFile | ConvertFrom-Json

# Paths
$watchFolder = $config.watchFolder
$logFile = $config.logFile
$libreOfficePath = $config.libreOfficePath

# Output Folders
$processedPdfDir = $config.processedPdfFolder
$processedDocxDir = $config.processedDocxFolder
$failedDir = $config.failedFolder

# Settings
$maxRetries = $config.maxRetries
$retryDelaySec = $config.retryDelaySec
$scanIntervalSec = $config.scanIntervalSec

# Helper Scripts
$pdf2docxScript = Join-Path (Split-Path $MyInvocation.MyCommand.Path) "pdf2docx_run.py"

# --- Ensure Directories Exist ---
$requiredDirs = @($watchFolder, $processedPdfDir, $processedDocxDir, $failedDir, (Split-Path $logFile -Parent))
foreach ($dir in $requiredDirs) {
    if (-not (Test-Path $dir)) { Start-Sleep -Milliseconds 100; New-Item -ItemType Directory -Path $dir -Force | Out-Null }
}

# --- Processing Function ---
function Process-Item {
    param ([string]$FilePath)

    $fileName = (Get-Item -LiteralPath $FilePath).Name
    $ext = (Get-Item -LiteralPath $FilePath).Extension.ToLower()
    $baseName = (Get-Item -LiteralPath $FilePath).BaseName
    
    # Locking
    $lockFile = "$FilePath.lock"
    if (Test-Path $lockFile) { return } 
    
    try {
        New-Item -Path $lockFile -ItemType File -ErrorAction Stop | Out-Null
    }
    catch { return }

    Write-ProLog -Path $logFile -Level "INFO" -Message "Locked and starting processing: '$fileName'"

    # Retry Loop
    for ($i = 1; $i -le $maxRetries; $i++) {
        $success = $false
        try {
            # -----------------------------------------------------------------
            # 1. PDF -> DOCX (with OCR)
            # -----------------------------------------------------------------
            if ($ext -eq ".pdf") {
                $ocrTemp = Join-Path $watchFolder "$baseName`_ocr_temp.pdf"
                if (Test-Path $ocrTemp) { Remove-Item -Force $ocrTemp -ErrorAction SilentlyContinue }

                Write-ProLog -Path $logFile -Level "INFO" -Message "Running OCR on '$fileName'..."
                $p = Start-Process -FilePath "ocrmypdf" -ArgumentList "--force-ocr --output-type pdf `"$FilePath`" `"$ocrTemp`"" -Wait -NoNewWindow -PassThru
                 
                if ($p.ExitCode -ne 0 -or -not (Test-Path $ocrTemp)) { throw "OCR Failed with exit code $($p.ExitCode)" }

                Write-ProLog -Path $logFile -Level "INFO" -Message "Converting to DOCX..."
                $outDocx = Join-Path $processedDocxDir "$baseName.docx"
                $p2 = Start-Process -FilePath "python" -ArgumentList "`"$pdf2docxScript`" `"$ocrTemp`" `"$outDocx`"" -Wait -NoNewWindow -PassThru
                 
                if ($p2.ExitCode -eq 0 -and (Test-Path $outDocx)) {
                    Move-Item -LiteralPath $FilePath -Destination (Join-Path $processedPdfDir $fileName) -Force
                    $success = $true
                    Show-Notification -Title "FileFlow Pro" -Message "Converted PDF to DOCX: $fileName"
                }
                else { throw "PDF2DOCX Failed (Exit: $($p2.ExitCode))" }
                 
                if (Test-Path $ocrTemp) { Remove-Item -Force $ocrTemp -ErrorAction SilentlyContinue }
            }

            # -----------------------------------------------------------------
            # 2. DOCX/PPTX -> PDF
            # -----------------------------------------------------------------
            elseif ($ext -in @(".docx", ".pptx")) {
                Write-ProLog -Path $logFile -Level "INFO" -Message "Converting Office Doc..."
                
                $args = "--headless --invisible --nologo --norestore --convert-to pdf `"$FilePath`" --outdir `"$processedPdfDir`""
                $p = Start-Process -FilePath $libreOfficePath -ArgumentList $args -Wait -NoNewWindow -PassThru
                
                $expectedPdf = Join-Path $processedPdfDir "$baseName.pdf"
                
                if ($p.ExitCode -eq 0 -and (Test-Path $expectedPdf)) {
                    Move-Item -LiteralPath $FilePath -Destination (Join-Path $processedDocxDir $fileName) -Force
                    $success = $true
                    Show-Notification -Title "FileFlow Pro" -Message "Converted Doc to PDF: $fileName"
                }
                else { throw "LibreOffice conversion failed (Exit: $($p.ExitCode))" }
            }

            # -----------------------------------------------------------------
            # 3. IMAGES -> PDF
            # -----------------------------------------------------------------
            elseif ($ext -in @(".png", ".jpg", ".jpeg", ".tif", ".tiff")) {
                Write-ProLog -Path $logFile -Level "INFO" -Message "Converting Image to PDF..."
                $outPdf = Join-Path $processedPdfDir "$baseName.pdf"
                
                $p = Start-Process -FilePath "ocrmypdf" -ArgumentList "--image-dpi 300 --output-type pdf `"$FilePath`" `"$outPdf`"" -Wait -NoNewWindow -PassThru
                
                if ($p.ExitCode -eq 0 -and (Test-Path $outPdf)) {
                    Move-Item -LiteralPath $FilePath -Destination (Join-Path $processedPdfDir $fileName) -Force
                    $success = $true
                    Show-Notification -Title "FileFlow Pro" -Message "Converted Image to PDF: $fileName"
                }
                else { throw "Image conversion failed (Exit: $($p.ExitCode))" }
            }
            else {
                Write-ProLog -Path $logFile -Level "WARN" -Message "Unsupported file: $fileName"
                Move-Item -LiteralPath $FilePath -Destination (Join-Path $failedDir $fileName) -Force
                $success = $true
            }

            if ($success) {
                Write-ProLog -Path $logFile -Level "SUCCESS" -Message "Processed '$fileName'."
                Remove-Item $lockFile -Force
                return
            }

        }
        catch {
            $msg = $_.Exception.Message
            if ($i -lt $maxRetries) {
                Write-ProLog -Path $logFile -Level "WARN" -Message "Attempt $i failed for '$fileName': $msg. Retrying..."
                Start-Sleep -Seconds $retryDelaySec
            }
            else {
                Write-ProLog -Path $logFile -Level "ERROR" -Message "Final Failure for '$fileName': $msg"
                Show-Notification -Title "FileFlow Pro Error" -Message "Failed to process: $fileName"
                try { Move-Item -LiteralPath $FilePath -Destination (Join-Path $failedDir $fileName) -Force } catch {}
                Remove-Item $lockFile -Force
                return
            }
        }
    }
}

# --- Main Loop ---
Write-ProLog -Path $logFile -Level "INFO" -Message "FileFlow Pro Service Started. Monitoring $watchFolder"

while ($true) {
    $files = Get-ChildItem -Path $watchFolder -File | Where-Object { 
        -not $_.Name.EndsWith(".lock") -and -not (Test-Path "$($_.FullName).lock") 
    }

    if ($files) {
        foreach ($file in $files) {
            Process-Item -FilePath $file.FullName
        }
    }
    
    Start-Sleep -Seconds $scanIntervalSec
}
