# FileFlow Pro

**Commercial Grade File Conversion Service**

![Version](https://img.shields.io/badge/version-1.0.0-blue.svg) ![Platform](https://img.shields.io/badge/platform-Windows-lightgrey.svg)

FileFlow Pro is a robust, background service for Windows that automatically converts documents dropped into a "watch folder". It is designed for reliability, performance, and seamless user experience with native Toast Notifications.

## Features

- **Automated Workflow**: Just drop files in, get converted files out.
- **Background Service**: Runs silently in the background (hidden).
- **Format Support**:
    -   **PDF** → **DOCX** (with OCR)
    -   **DOCX/PPTX** → **PDF**
    -   **Images** (PNG, JPG, TIFF) → **PDF**
- **Smart Notifications**: Instant Windows Toast notifications on success or failure.
- **Enterprise Logging**: Auto-rotating logs to ensure disk space performance.
- **Retry Logic**: Automatically retries failed files for transient errors.

## Installation

1.  **Prerequisites**:
    -   **PowerShell 5.1** or newer.
    -   **Python 3.x** (Added to PATH).
    -   **LibreOffice** (Default: `C:\Program Files\LibreOffice\program\soffice.exe`).
    -   Run `pip install ocrmypdf pdf2docx` to install required Python libraries.

2.  **Setup**:
    -   Right-click `FileFlowPro-Installer.ps1` and select **Run with PowerShell**.
    -   *Note: Administrator privileges are required to register the Scheduled Task.*

3.  **Verification**:
    -   The installer will create two shortcuts on your Desktop:
        -   `FileFlow Watch`: The folder to drop files into.
        -   `Start FileFlow Pro`: To manually start the service if needed.

## Configuration

Settings are stored in `config.json`:

```json
{
    "watchFolder": ".../watch",
    "logFile": ".../engine/FileFlow.log",
    "libreOfficePath": "C:\\Program Files\\LibreOffice\\program\\soffice.exe",
    "scanIntervalSec": 15,
    "maxRetries": 5
}
```

## Directory Structure

```
FileFlowPro/
├── engine/             # Core service scripts
├── watch/              # Drop files here
├── processed/          # Pick up converted files here
│   ├── pdf/
│   └── docx/
└── failed/             # Files that could not be processed
```

## Troubleshooting

-   **Service not starting?** Check `engine/FileFlow.log` for errors.
-   **No Notifications?** Ensure "Focus Assist" is off in Windows Settings.
-   **PDF conversion failed?** Ensure `ocrmypdf` is installed and accessible.

## Team

-   **Adil mahajan**
-   **Tavishi Amla**
-   **Gourav Sharma**
---
*Built with PowerShell & Python*
