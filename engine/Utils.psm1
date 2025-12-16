<#
.SYNOPSIS
  Utility functions for FileFlow Pro (Commercial Grade)
#>

function Write-ProLog {
    param(
        [string]$Path,
        [string]$Level,
        [string]$Message,
        [int]$MaxLogSizeBytes = 5242880 # 5MB default
    )
    
    # Rotation Logic
    if (Test-Path $Path) {
        $size = (Get-Item $Path).Length
        if ($size -gt $MaxLogSizeBytes) {
            $ts = Get-Date -Format "yyyyMMdd-HHmmss"
            $archivePath = "$Path.$ts.old"
            Rename-Item -Path $Path -NewName (Split-Path $archivePath -Leaf) -Force
            # Verify and recreated
            New-Item -Path $Path -ItemType File -Force | Out-Null
        }
    }

    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = "$timestamp - [$Level] $Message"
    Add-Content -Path $Path -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
    
    # Optional: Write to Console if interactive
    Write-Host $line -ForegroundColor $(
        switch ($Level) {
            "ERROR" { "Red" }
            "WARN" { "Yellow" }
            "SUCCESS" { "Green" }
            Default { "White" }
        }
    )
}

function Show-Notification {
    param(
        [string]$Title,
        [string]$Message,
        [string]$IconPath = "" 
    )

    # Use native PowerShell XML for Toast (Compatible with Win 10/11)
    # This avoids external dependencies like BurntToast module
    
    $xml = @"
<toast>
    <visual>
        <binding template="ToastGeneric">
            <text>$Title</text>
            <text>$Message</text>
        </binding>
    </visual>
</toast>
"@
    
    try {
        $XmlDocument = [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime]::new()
        $XmlDocument.LoadXml($xml)
        $ToastNotification = [Windows.UI.Notifications.ToastNotification, Windows.UI.Notifications, ContentType = WindowsRuntime]::new($XmlDocument)
        $Notifier = [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]::CreateToastNotifier("FileFlow Pro")
        $Notifier.Show($ToastNotification)
    }
    catch {
        # Fallback if Toast fails (e.g. older PS version or restricted env)
        Write-Host "NOTIFICATION SKIPPED: $Title - $Message" -ForegroundColor DarkGray
    }
}
