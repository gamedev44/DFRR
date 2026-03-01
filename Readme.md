```
        _                _          _               _      
      /\ \             /\ \       /\ \            /\ \    
     /  \ \____       /  \ \     /  \ \          /  \ \   
    / /\ \_____\     / /\ \ \   / /\ \ \        / /\ \ \  
   / / /\/___  /    / / /\ \_\ / / /\ \_\      / / /\ \_\ 
  / / /   / / /    / /_/_ \/_// / /_/ / /     / / /_/ / / 
 / / /   / / /    / /____/\  / / /__\/ /     / / /__\/ /  
/ / /   / / /    / /\____\/ / / /_____/     / / /_____/   
\ \ \__/ / /_   / / /_     / / /\ \ \  _   / / /\ \ \     
 \ \___\/ //\_\/ / //\_\  / / /  \ \ \/\_\/ / /  \ \ \    
  \/_____/ \/_/\/_/ \/_/  \/_/    \_\/\/_/\/_/    \_\/    
```

# Deep File Root Recovery Tools — v4.0

> **Author:** Iron Will Interactive | I.W.I  
> **Platform:** Windows 10 / 11  
> **Requires:** PowerShell 5.1+ · Run as Administrator

---

## Overview

**Deep File Root Recovery Tools** is a menu-driven PowerShell recovery suite designed to detect, neutralize, and fully document malware infections on Windows systems — with a particular focus on Discord injection attacks, crypto miners, RATs, and persistence mechanisms.

The tool runs 11 deep-scan phases, creates a System Restore Point before making any changes, and produces a fully readable audit trail with evidence copies of everything it finds.

---

## Requirements

| Requirement | Detail |
|---|---|
| OS | Windows 10 or Windows 11 |
| PowerShell | 5.1 or later (pre-installed on Win 10/11) |
| Privileges | **Must be run as Administrator** |
| Execution Policy | See [Running the Script](#running-the-script) |

---

## Running the Script

### Step 1 — Allow Execution (one-time)

Open **PowerShell as Administrator** and run:

```powershell
Set-ExecutionPolicy Bypass -Scope Process
```

### Step 2 — Launch the Tool

Right-click `DEEP_FILE_ROOT_RECOVERY.ps1` → **Run with PowerShell**

**OR** from an elevated PowerShell prompt:

```powershell
.\DEEP_FILE_ROOT_RECOVERY.ps1
```

> The tool will display the banner and drop you into the interactive menu. Everything is menu-driven from that point.

---

## Main Menu

```
  ┌─────────────────────────────────────────────────────────┐
  │                    MAIN MENU                            │
  ├─────────────────────────────────────────────────────────┤
  │  [1]  Full System Clean (All Phases + Restore Point)    │
  │  [2]  Create Restore Point Only                         │
  ├─────────────────────────────────────────────────────────┤
  │               INDIVIDUAL PHASES                         │
  ├─────────────────────────────────────────────────────────┤
  │  [3]  Kill Malicious Processes                          │
  │  [4]  Discord Deep Purge                                │
  │  [5]  Registry Persistence Cleanup                      │
  │  [6]  Scheduled Task Audit & Removal                    │
  │  [7]  Filesystem Threat Scan                            │
  │  [8]  Hosts File & DNS Repair                           │
  │  [9]  Windows Service Audit                             │
  │  [10] Browser Extension Audit                           │
  │  [11] Force Defender Update & Scan                      │
  │  [12] System File Repair (DISM + SFC)                   │
  │  [13] Temp & Cache Purge                                │
  ├─────────────────────────────────────────────────────────┤
  │  [V]  View Log File                                     │
  │  [O]  Open Log Folder                                   │
  │  [R]  Generate Final Report                             │
  │  [X]  Exit                                              │
  └─────────────────────────────────────────────────────────┘
```

> **Live counters** at the bottom of the menu show **Issues Found** and **Items Cleaned** updating in real time as you run phases.

---

## Phase Reference

### Phase 1 — Process Termination
Kills Discord (all variants), known crypto miners (XMRig, NiceHash, T-Rex, PhoenixMiner, lolMiner, etc.), common RAT process names (AsyncRAT, DCRat, Remcos, NjRAT, etc.), and any process running from `\Temp\`, `\AppData\`, or `\Users\Public\`. Also flags processes with no file path on disk — a common indicator of process hollowing or injection.

### Phase 2 — Discord Deep Purge
Scans all Discord AppData folders **before wiping** — checking `index.js` files for injection signatures (token grabbers, webhook exfiltration, eval obfuscation, outbound HTTP). Evidence copies are saved to the log folder. All Discord data directories are then fully removed across all variants (Stable, PTB, Canary, Development). Reinstall fresh after reboot.

### Phase 3 — Registry Persistence Cleanup
Audits all `Run`, `RunOnce`, and `RunOnceEx` keys (HKLM + HKCU + WOW64 node) for suspicious entries. Also checks for:
- **Winlogon Shell / Userinit hijacks** — restores to defaults if tampered
- **IFEO debugger hijacks** — removes unauthorized debugger attachments on legitimate executables
- **AppInit_DLLs injection** — clears and disables the registry value

### Phase 4 — Scheduled Task Audit & Cleanup
Finds tasks created in the last 14 days or tasks whose actions reference suspicious paths and commands (`mshta`, `wscript`, `powershell -bypass`, `certutil`, `bitsadmin`, etc.). Disables and unregisters all flagged tasks.

### Phase 5 — Filesystem Threat Scan
Scans Temp, AppData, Downloads, Documents, ProgramData, and Public folders for:
- Script files (`.vbs`, `.js`, `.hta`, `.bat`, `.ps1`, `.wsh`, `.wsf`, `.scr`, `.pif`) with malware names or malicious content patterns
- Executables named after known malware families
- Hidden executables in the user profile root

Flagged files are **copied as evidence** before deletion.

### Phase 6 — Hosts File & DNS Integrity
Audits the Windows hosts file for non-standard entries, backs it up, then restores a clean copy. Resets the full network stack (`ipconfig /flushdns`, `netsh winsock reset`, `netsh int ip reset`). Checks all network adapter DNS servers against a known-good list and flags unusual resolvers.

### Phase 7 — Windows Service Audit
Scans all Windows services for those running from suspicious paths (Temp, AppData, Public). Stops and disables flagged services.

### Phase 8 — Browser Extension Audit
Reads `manifest.json` from Chrome, Edge, and Brave extension directories. Flags extensions requesting high-risk permissions (`<all_urls>`, `nativeMessaging`, `debugger`) and logs moderate-risk permissions (`tabs`, `webRequest`, `cookies`, `history`).

### Phase 9 — Defender Force Update & Scan
Forces a Windows Defender signature update, then launches a Quick Scan in the background. Checks if real-time protection has been disabled and attempts to re-enable it.

### Phase 10 — System File Integrity Repair
Runs `DISM /Online /Cleanup-Image /RestoreHealth` followed by `SFC /scannow`. Full output from both tools is saved as separate `.txt` files in the log folder.

### Phase 11 — Temp & Cache Purge
Wipes all user and system temp directories, the INetCache, WebCache, and Windows Prefetch folder. Reports how many items were removed per location.

---

## Restore Point

When running **Option 1 (Full Clean)** or **Option 2 (Restore Point Only)**, the tool calls `Checkpoint-Computer` to create a Windows System Restore snapshot before making any changes. This allows you to roll back if needed via **System Properties → System Protection → System Restore**.

- System Restore is automatically enabled on `C:\` if it was previously disabled.
- If the restore point cannot be created (e.g. blocked by policy), the tool logs a warning and continues.

---

## Log & Evidence Output

Every session creates a timestamped folder on your Desktop:

```
%USERPROFILE%\Desktop\IWI_RecoveryLogs_YYYYMMDD_HHmmss\
```

### Files in the log folder

| File | Contents |
|---|---|
| `IWI_Recovery_Report.txt` | Full timestamped session log with `[INFO]` / `[THREAT]` / `[CLEAN]` / `[WARN]` levels, plus a final summary |
| `INJECTED_*.js.txt` | Copies of Discord `index.js` files confirmed to contain injection code |
| `FLAGGED_*` | Malicious scripts copied before deletion |
| `FLAGGED_CONTENT_*` | Scripts flagged by content pattern before deletion |
| `SUSPECT_EXE_*` | Executables with malware-matching filenames (copied, not deleted) |
| `HIDDEN_*` | Hidden executables found in profile root |
| `SUSPECT_DLL_*` | Unexpected DLLs found inside Discord folders |
| `hosts_original.bak` | Your original hosts file before restoration |
| `dism_output.txt` | Full DISM repair output |
| `sfc_output.txt` | Full SFC /scannow output |

> Use **[V] View Log** from the menu to open the report in Notepad, or **[O] Open Folder** to browse all evidence files.

---

## Log Format

Every log line follows this format:

```
[HH:mm:ss][LEVEL] Message
```

| Level | Meaning |
|---|---|
| `[INFO]` | General status and progress messages |
| `[THREAT]` | A malicious item was detected |
| `[CLEAN]` | A malicious item was removed or a system was restored |
| `[WARN]` | Suspicious but not confirmed — review manually |

---

## After Running — Next Steps

1. **Reboot your PC immediately** after the clean completes
2. **Reinstall Discord** from [https://discord.com/download](https://discord.com/download)
3. **Change all passwords** — if Discord injection was confirmed, your token was likely stolen and used to access your account. Change your Discord password and enable 2FA
4. **Review the evidence files** in the log folder for anything captured
5. **Check Windows Security** for Defender scan results
6. **Verify your browser extensions** — remove anything you don't recognize

---

## What It Does NOT Do

- Does not connect to the internet or send any data anywhere
- Does not modify any files outside of the scan targets listed above (except hosts file restoration)
- Does not quarantine files — flagged items are either **deleted** (confirmed malicious) or **copied to the log folder** for your review
- Does not replace a full antivirus solution — run a full Malwarebytes or Defender scan after use

---

## Disclaimer

> This tool makes real system changes including process termination, registry key removal, scheduled task deletion, service disabling, and file deletion. A **System Restore Point is created automatically** before the Full Clean runs. Use at your own risk. Iron Will Interactive / I.W.I accepts no liability for data loss or system issues arising from use of this tool.

---

## Credits

**Deep File Root Recovery Tools v4.0**  
Developed by **Iron Will Interactive | I.W.I**

---

*Run clean. Stay clean.*