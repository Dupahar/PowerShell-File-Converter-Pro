const { invoke } = window.__TAURI__.core;
const { open } = window.__TAURI__.dialog;

// UI Elements
const statusBadge = document.getElementById("status-badge");
const toggleBtn = document.getElementById("toggle-btn");
const statusText = document.getElementById("service-status-text");
const watchInput = document.getElementById("watch-folder-input");
const browseBtn = document.getElementById("browse-btn");
const logWindow = document.getElementById("log-window");
const installSection = document.getElementById("install-section");
const installBtn = document.getElementById("install-btn");

let isRunning = false;
let isInstalled = false;

// Wrapper to prevent Infinite Hangs
async function invokeWithTimeout(cmd, args = {}, timeoutMs = 5000) {
  return Promise.race([
    invoke(cmd, args),
    new Promise((_, reject) =>
      setTimeout(() => reject(new Error("Timeout calling " + cmd)), timeoutMs)
    )
  ]);
}

async function updateStatus() {
  try {
    // 5s timeout for status check
    const status = await invokeWithTimeout("get_service_status", {}, 5000);

    // Status Logic
    if (status === "Not Installed") {
      isInstalled = false;
      statusText.innerText = "Not Installed";
      statusBadge.innerText = "SETUP REQUIRED";
      statusBadge.className = "status-badge stopped";

      toggleBtn.style.display = "none";
      installSection.style.display = "block";
    }
    else {
      isInstalled = true;
      installSection.style.display = "none";
      toggleBtn.style.display = "block";

      if (status === "Running") {
        isRunning = true;
        statusText.innerText = "Service Running";
        statusBadge.innerText = "ONLINE";
        statusBadge.className = "status-badge running";
        toggleBtn.innerText = "STOP SERVICE";
        toggleBtn.className = "cyber-btn stop";
        toggleBtn.disabled = false;
      }
      else if (status === "Disabled") {
        isRunning = false;
        statusText.innerText = "Service Disabled";
        statusBadge.innerText = "DISABLED";
        statusBadge.className = "status-badge stopped";
        toggleBtn.innerText = "ENABLE SERVICE";
        toggleBtn.className = "cyber-btn";
        toggleBtn.disabled = false;
      }
      else {
        // Ready / Stopped
        isRunning = false;
        statusText.innerText = "Service Stopped";
        statusBadge.innerText = "OFFLINE";
        statusBadge.className = "status-badge stopped";
        toggleBtn.innerText = "START SERVICE";
        toggleBtn.className = "cyber-btn";
        toggleBtn.disabled = false;
      }
    }

  } catch (err) {
    log("Status Check Failed: " + err);
    statusText.innerText = "Connection Error";
    statusBadge.innerText = "ERROR";
    statusBadge.className = "status-badge stopped";
  } finally {
    // Recursive poll - prevents stacking
    setTimeout(updateStatus, 3000);
  }
}

async function toggleService() {
  if (!isInstalled) return;

  toggleBtn.disabled = true;
  toggleBtn.innerText = "WORKING...";

  try {
    const res = await invokeWithTimeout("toggle_service", { enable: !isRunning }, 10000);
    log("Command: " + res);
  } catch (err) {
    log("Error: " + err);
    alert("Operation failed. Ensure you are running as Administrator.\nDetails: " + err);
  }
  // status update will catch the change
}

async function installService() {
  installBtn.disabled = true;
  installBtn.innerText = "INSTALLING...";
  log("Starting Installation...");

  try {
    const res = await invokeWithTimeout("install_service", {}, 15000); // 15s for install
    log("Result: " + res);
    alert("Installation Complete! The service is ready.");
    await loadConfig();
  } catch (err) {
    log("Install Error: " + err);
    alert("Installation Failed: " + err);
    installBtn.innerText = "RETRY INSTALL";
    installBtn.disabled = false;
  }
}

async function loadConfig() {
  try {
    const folder = await invokeWithTimeout("get_watch_folder", {}, 2000);
    watchInput.value = folder;
  } catch (err) {
    watchInput.value = "Error loading config";
    log("Config load failed: " + err);
  }
}

async function browseFolder() {
  try {
    const selected = await open({
      directory: true,
      multiple: false,
      title: "Select Watch Folder"
    });

    if (selected) {
      await invokeWithTimeout("set_watch_folder", { newPath: selected });
      watchInput.value = selected;
      log("Watch folder updated.");
    }
  } catch (err) {
    log("Browse error: " + err);
  }
}

function log(msg) {
  const p = document.createElement("p");
  p.className = "log-entry";
  p.innerText = `[${new Date().toLocaleTimeString()}] ${msg}`;
  logWindow.prepend(p);
  if (logWindow.children.length > 50) logWindow.lastChild.remove();
}

// Event Listeners
toggleBtn.addEventListener("click", toggleService);
installBtn.addEventListener("click", installService);
browseBtn.onclick = browseFolder;

// Init
window.addEventListener("DOMContentLoaded", () => {
  log("GUI v1.3 Initialized.");
  loadConfig();
  updateStatus(); // Starts the loop
});
