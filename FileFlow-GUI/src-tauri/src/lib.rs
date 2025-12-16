use tauri::Manager;
use std::process::Command;
use std::path::PathBuf;
use std::fs;
use std::os::windows::process::CommandExt;

const CREATE_NO_WINDOW: u32 = 0x08000000;

// --- Helper: Find Config Path ---
fn get_base_dir() -> PathBuf {
    let mut path = std::env::current_exe().unwrap_or_default();
    path.pop(); // exe dir
    
    // Check if we are in release (project/src-tauri/target/release)
    if path.join("config.json").exists() { return path; }
    
    // Check dev (project/src-tauri)
    if path.join("../../../config.json").exists() { 
        return path.join("../../../");
    }

    // Fallback or explicit dev path
    PathBuf::from("C:\\Users\\mahaj\\Downloads\\PowerShell-File-Converter-master\\PowerShell-File-Converter-Pro")
}

// --- Commands ---

#[tauri::command]
async fn get_service_status() -> Result<String, String> {
    println!("Checking status via PowerShell...");
    // Reverted to PowerShell: schtasks was hanging or unreliable in this env.
    // Kept Async to ensure UI doesn't freeze.
    let output = Command::new("powershell")
        .args(&["-NoProfile", "-WindowStyle", "Hidden", "-Command", "Get-ScheduledTask -TaskName FileFlowPro | Select-Object -ExpandProperty State"])
        .creation_flags(CREATE_NO_WINDOW)
        .output()
        .map_err(|e| e.to_string())?;
    
    if !output.status.success() {
        println!("Status Check Failed/Not Installed");
        return Ok("Not Installed".to_string());
    }
    
    let stdout = String::from_utf8_lossy(&output.stdout).trim().to_string();
    println!("Status: {}", stdout);
    if stdout.is_empty() { return Ok("Not Installed".to_string()); }
    
    Ok(stdout)
}

#[tauri::command]
async fn toggle_service(enable: bool) -> Result<String, String> {
    // Use schtasks for speed where possible, but PowerShell is safer for State changes
    let cmd = if enable {
        "Enable-ScheduledTask -TaskName FileFlowPro -ErrorAction SilentlyContinue; Start-ScheduledTask -TaskName FileFlowPro"
    } else {
        "Stop-ScheduledTask -TaskName FileFlowPro -ErrorAction SilentlyContinue; Disable-ScheduledTask -TaskName FileFlowPro"
    };

    let output = Command::new("powershell")
        .args(&["-NoProfile", "-WindowStyle", "Hidden", "-Command", cmd])
        .creation_flags(CREATE_NO_WINDOW)
        .output()
        .map_err(|e| e.to_string())?;

    if output.status.success() {
        Ok(if enable { "Running".to_string() } else { "Disabled".to_string() })
    } else {
        Err(String::from_utf8_lossy(&output.stderr).to_string())
    }
}

#[tauri::command]
async fn install_service() -> Result<String, String> {
    let base = get_base_dir();
    let engine_script = base.join("engine").join("Start-Service.ps1");
    
    if !engine_script.exists() {
        return Err(format!("Engine script not found at: {:?}", engine_script));
    }

    // Create Directories
    let dirs = vec!["watch", "processed/pdf", "processed/docx", "failed"];
    for d in dirs {
        let p = base.join(d);
        if !p.exists() {
            fs::create_dir_all(&p).map_err(|e| e.to_string())?;
        }
    }

    // Register Task via PowerShell (Best for complexity of Triggers)
    let ps_cmd = format!(
        "$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-WindowStyle Hidden -ExecutionPolicy Bypass -File \"{}\"'; \
        $trigger = New-ScheduledTaskTrigger -AtLogon; \
        $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Days 365); \
        Unregister-ScheduledTask -TaskName FileFlowPro -Confirm:$false -ErrorAction SilentlyContinue; \
        Register-ScheduledTask -TaskName FileFlowPro -Action $action -Trigger $trigger -Settings $settings -Description 'FileFlow Pro Service'",
        engine_script.display()
    );

    let output = Command::new("powershell")
        .args(&["-NoProfile", "-WindowStyle", "Hidden", "-Command", &ps_cmd])
        .creation_flags(CREATE_NO_WINDOW)
        .output()
        .map_err(|e| e.to_string())?;

    if output.status.success() {
        Ok("Installed Successfully".to_string())
    } else {
        Err(String::from_utf8_lossy(&output.stderr).to_string())
    }
}

#[tauri::command]
async fn get_watch_folder() -> Result<String, String> {
    let base = get_base_dir();
    let path = base.join("config.json");
    if let Ok(content) = fs::read_to_string(&path) {
        if let Ok(json) = serde_json::from_str::<serde_json::Value>(&content) {
            return Ok(json["watchFolder"].as_str().unwrap_or("").to_string());
        }
    }
    Ok("Error reading config".to_string())
}

#[tauri::command]
async fn set_watch_folder(new_path: String) -> Result<(), String> {
    let base = get_base_dir();
    let path = base.join("config.json");
    let content = fs::read_to_string(&path).map_err(|e| e.to_string())?;
    let mut json: serde_json::Value = serde_json::from_str(&content).map_err(|e| e.to_string())?;
    
    json["watchFolder"] = serde_json::Value::String(new_path);
    
    fs::write(&path, serde_json::to_string_pretty(&json).unwrap()).map_err(|e| e.to_string())?;
    Ok(())
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .plugin(tauri_plugin_shell::init())
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_fs::init()) 
        .invoke_handler(tauri::generate_handler![
            get_service_status, 
            toggle_service,
            install_service,
            get_watch_folder, 
            set_watch_folder
        ])
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
