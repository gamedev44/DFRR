#Requires -RunAsAdministrator
<#
========================================================================
  Deep File Root Recovery Tools  v4.0
  Author : Iron Will Interactive | I.W.I
  Menu-driven system recovery, deep threat scan, and Discord purge.
  Run as Administrator.
========================================================================
#>

Set-StrictMode -Off
$ErrorActionPreference = "SilentlyContinue"
$ProgressPreference    = "SilentlyContinue"
$WarningPreference     = "SilentlyContinue"

# ============================================================
# GLOBALS
# ============================================================
$Global:LogDir     = ""
$Global:LogFile    = ""
$Global:SessionLog = [System.Collections.Generic.List[string]]::new()
$Global:IssuesFound = 0
$Global:ItemsCleaned = 0

$Global:SuspiciousPatterns = '(?i)(\\temp\\|appdata\\roaming\\[^\\]+\.exe|programdata\\(?!microsoft)[^\\]+|\.bat[''"\s]|\.vbs[''"\s]|\.js[''"\s]|mshta|wscript|cscript|powershell.*hidden|powershell.*bypass|powershell.*encoded|cmd[\s].*\/c|regsvr32|rundll32.*http|certutil.*http|bitsadmin)'
$Global:MalwareNamePattern  = '(?i)(stealer|grabber|inject|payload|hack|rat\b|keylog|miner|crypter|loader|dropper|bypass|exploit|trojan|rootkit|reverse.?shell|c2\b|cnc\b|bot\b)'
$Global:MalwareContentPattern = '(?i)(invoke-expression|iex\s*\(|downloadstring|downloadfile|new-object.*webclient|certutil.*-decode|bitsadmin.*transfer|regsvr32.*scrobj|mshta.*http|wscript.*http)'

# ============================================================
# LOGGING FUNCTIONS
# ============================================================
function Init-Logging {
    $Global:LogDir  = "$env:USERPROFILE\Desktop\IWI_RecoveryLogs_$(Get-Date -f 'yyyyMMdd_HHmmss')"
    $Global:LogFile = "$Global:LogDir\IWI_Recovery_Report.txt"
    New-Item -ItemType Directory -Path $Global:LogDir -Force | Out-Null

    $header = @"
========================================================================
  Deep File Root Recovery Tools  v4.0
  Iron Will Interactive | I.W.I
  Session: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
  User   : $env:USERNAME
  Host   : $env:COMPUTERNAME
  OS     : $((Get-CimInstance Win32_OperatingSystem).Caption)
========================================================================

"@
    Set-Content -Path $Global:LogFile -Value $header -Encoding UTF8
}

function Log {
    param(
        [string]$Msg,
        [string]$Color   = "White",
        [string]$Level   = "INFO"
    )
    $ts   = Get-Date -Format "HH:mm:ss"
    $line = "[$ts][$Level] $Msg"
    Write-Host $line -ForegroundColor $Color
    Add-Content -Path $Global:LogFile -Value $line -Encoding UTF8
    $Global:SessionLog.Add($line)
}

function Log-Section {
    param([string]$Title)
    $bar  = "-" * 68
    $head = "`n$bar`n  $Title`n$bar"
    Write-Host "`n$bar" -ForegroundColor DarkCyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host "$bar" -ForegroundColor DarkCyan
    Add-Content -Path $Global:LogFile -Value $head -Encoding UTF8
}

function Log-Raw {
    param([string]$Msg)
    Add-Content -Path $Global:LogFile -Value $Msg -Encoding UTF8
}

function Log-Issue {
    param([string]$Msg)
    $Global:IssuesFound++
    Log $Msg "Red" "THREAT"
}

function Log-Cleaned {
    param([string]$Msg)
    $Global:ItemsCleaned++
    Log $Msg "Green" "CLEAN"
}

# ============================================================
# BANNER
# ============================================================
function Show-Banner {
    Clear-Host
    Write-Host ""
    Write-Host "        _                _          _               _      " -ForegroundColor Cyan
    Write-Host "      /\ \             /\ \       /\ \            /\ \    " -ForegroundColor Cyan
    Write-Host "     /  \ \____       /  \ \     /  \ \          /  \ \   " -ForegroundColor Cyan
    Write-Host "    / /\ \_____\     / /\ \ \   / /\ \ \        / /\ \ \  " -ForegroundColor Cyan
    Write-Host "   / / /\/___  /    / / /\ \_\ / / /\ \_\      / / /\ \_\ " -ForegroundColor DarkCyan
    Write-Host "  / / /   / / /    / /_/_ \/_// / /_/ / /     / / /_/ / / " -ForegroundColor DarkCyan
    Write-Host " / / /   / / /    / /____/\  / / /__\/ /     / / /__\/ /  " -ForegroundColor DarkCyan
    Write-Host "/ / /   / / /    / /\____\/ / / /_____/     / / /_____/   " -ForegroundColor Blue
    Write-Host "\ \ \__/ / /_   / / /_     / / /\ \ \  _   / / /\ \ \     " -ForegroundColor Blue
    Write-Host " \ \___\/ //\_\/ / //\_\  / / /  \ \ \/\_\/ / /  \ \ \   " -ForegroundColor Blue
    Write-Host "  \/_____/ \/_/\/_/ \/_/  \/_/    \_\/\/_/\/_/    \_\/   " -ForegroundColor DarkBlue
    Write-Host ""
    Write-Host "  ================================================================" -ForegroundColor DarkCyan
    Write-Host "    Deep File Root Recovery Tools                          v4.0   " -ForegroundColor White
    Write-Host "    Iron Will Interactive  |  I.W.I                               " -ForegroundColor Cyan
    Write-Host "  ================================================================" -ForegroundColor DarkCyan
    Write-Host ""
}

# ============================================================
# RESTORE POINT
# ============================================================
function Create-RestorePoint {
    param([string]$Description = "IWI Deep Recovery Tools - Pre-Clean Snapshot")
    Log-Section "CREATING SYSTEM RESTORE POINT"
    Log "  Creating restore point: '$Description'" "Yellow"
    try {
        # Enable System Restore on C: if disabled
        Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue

        $restoreArgs = @{
            Description              = $Description
            RestorePointType         = "MODIFY_SETTINGS"
            ErrorAction              = "Stop"
        }
        Checkpoint-Computer @restoreArgs
        Log "  [RESTORE POINT CREATED] '$Description'" "Green"
        Log-Raw "  Restore point timestamp: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
        return $true
    } catch {
        Log "  [WARNING] Could not create restore point: $($_.Exception.Message)" "Yellow" "WARN"
        Log "  Continuing without restore point..." "Yellow" "WARN"
        return $false
    }
}

# ============================================================
# PHASE FUNCTIONS
# ============================================================

function Phase-KillProcesses {
    Log-Section "PHASE 1 — PROCESS TERMINATION"

    $KillTargets = @(
        "Discord","DiscordPTB","DiscordCanary","DiscordDevelopment",
        "mshta","wscript","cscript","powershell_ise","AutoIt3","AutoIt3_x64",
        "xmrig","xmrig-cuda","xmrig-opencl","xmrig-notls",
        "nicehash","nbminer","t-rex","phoenixminer","lolminer",
        "teamredminer","gminer","miniZ","bzminer","nanominer","srbminer",
        "njrat","asyncrat","dcrat","remcos","nanocore","quasarrat",
        "nssm","cmd"
    )

    foreach ($proc in $KillTargets) {
        $found = Get-Process -Name $proc -ErrorAction SilentlyContinue
        if ($found) {
            $found | Stop-Process -Force -ErrorAction SilentlyContinue
            Log-Issue "  [KILLED] $proc (PID: $($found.Id -join ', '))"
        }
    }

    Log "  Scanning for processes in suspicious filesystem paths..." "Yellow"
    Get-Process | Where-Object {
        $_.Path -and $_.Path -match '(?i)(\\Temp\\|\\AppData\\Local\\Temp\\|\\ProgramData\\(?!Microsoft)[^\\]+\\[^\\]+\.exe|\\Users\\Public\\|\\AppData\\Roaming\\[^\\]+\.exe)'
    } | ForEach-Object {
        Log-Issue "  [SUSPICIOUS PROC] $($_.Name) | PID: $($_.Id) | $($_.Path)"
        Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue
    }

    Log "  Checking for pathless/potentially injected processes..." "Yellow"
    Get-Process | Where-Object {
        -not $_.Path -and
        $_.Name -notmatch '(?i)(idle|system|registry|smss|csrss|wininit|services|lsass|svchost|dwm|winlogon|fontdrvhost|spoolsv|memory compression|securityhealthservice)'
    } | ForEach-Object {
        Log "  [PATHLESS] $($_.Name) | PID: $($_.Id) — possible hollow/injected" "Yellow" "WARN"
    }

    Log "  Process phase complete." "Green"
}

function Phase-DiscordPurge {
    Log-Section "PHASE 2 — DISCORD DEEP PURGE"

    $AppData      = $env:APPDATA
    $LocalAppData = $env:LOCALAPPDATA
    $TempDir      = $env:TEMP

    $DiscordPaths = @(
        "$AppData\discord",        "$AppData\discordptb",
        "$AppData\discordcanary",  "$AppData\discorddevelopment",
        "$LocalAppData\Discord",   "$LocalAppData\DiscordPTB",
        "$LocalAppData\DiscordCanary", "$LocalAppData\DiscordDevelopment"
    )

    Log "  Pre-wipe injection evidence scan..." "Yellow"
    foreach ($dp in $DiscordPaths) {
        if (-not (Test-Path $dp)) { continue }

        Get-ChildItem -Path $dp -Recurse -Filter "index.js" -ErrorAction SilentlyContinue | ForEach-Object {
            $content = Get-Content $_.FullName -Raw -ErrorAction SilentlyContinue
            if ($content -match '(?i)(require\s*\(\s*[''"]http|webhook|\.token|injection|exploit|grabber|stealer|eval\s*\(|XMLHttpRequest|fetch\s*\(.*discord)') {
                Log-Issue "  [INJECTION CONFIRMED] $($_.FullName)"
                Copy-Item $_.FullName -Destination "$Global:LogDir\INJECTED_$(Get-Random).js.txt" -Force -ErrorAction SilentlyContinue
                Log-Raw "  Evidence copy saved."
            }
        }

        Get-ChildItem -Path $dp -Recurse -Include "*.js","*.json","*.asar" -ErrorAction SilentlyContinue | ForEach-Object {
            $content = Get-Content $_.FullName -Raw -ErrorAction SilentlyContinue
            $hits = @()
            if ($content -match '(?i)webhook\.discord\.com')           { $hits += "Discord Webhook" }
            if ($content -match '(?i)\.token')                         { $hits += "Token Reference" }
            if ($content -match '(?i)atob\s*\(')                       { $hits += "Base64 Decode" }
            if ($content -match '(?i)fromCharCode')                    { $hits += "CharCode Obfuscation" }
            if ($content -match '(?i)eval\s*\(')                       { $hits += "eval() call" }
            if ($content -match '(?i)XMLHttpRequest|fetch\s*\(.*http') { $hits += "Outbound HTTP" }
            if ($hits.Count -gt 0) {
                Log "  [SUSPECT JS] $($_.Name) | Flags: $($hits -join ', ')" "Yellow" "WARN"
            }
        }

        Get-ChildItem -Path $dp -Recurse -Filter "*.dll" -ErrorAction SilentlyContinue | Where-Object {
            $_.DirectoryName -notmatch '(?i)(modules|app-\d)'
        } | ForEach-Object {
            Log-Issue "  [UNEXPECTED DLL] $($_.FullName)"
            Copy-Item $_.FullName "$Global:LogDir\SUSPECT_DLL_$($_.Name)" -Force -ErrorAction SilentlyContinue
        }
    }

    foreach ($dp in $DiscordPaths) {
        if (Test-Path $dp) {
            Remove-Item -Path $dp -Recurse -Force -ErrorAction SilentlyContinue
            Log-Cleaned "  [PURGED] $dp"
        }
    }

    Get-ChildItem -Path $TempDir -Filter "*discord*" -Recurse -ErrorAction SilentlyContinue |
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    Log-Cleaned "  [PURGED] Discord temp artifacts"
    Log "  Reinstall Discord from https://discord.com/download after reboot." "Cyan"
}

function Phase-RegistryCleanup {
    Log-Section "PHASE 3 — REGISTRY PERSISTENCE AUDIT & CLEANUP"

    $RunKeys = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run",
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce",
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnceEx",
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run",
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\RunOnce"
    )

    foreach ($key in $RunKeys) {
        if (-not (Test-Path $key)) { continue }
        $props = Get-ItemProperty $key -ErrorAction SilentlyContinue
        $props.PSObject.Properties | Where-Object {
            $_.Name -notmatch '^PS' -and $_.Value -is [string] -and $_.Value -match $Global:SuspiciousPatterns
        } | ForEach-Object {
            Log-Issue "  [SUSPECT REGISTRY ENTRY]"
            Log-Raw "    Key  : $key"
            Log-Raw "    Name : $($_.Name)"
            Log-Raw "    Value: $($_.Value)"
            Remove-ItemProperty -Path $key -Name $_.Name -Force -ErrorAction SilentlyContinue
            Log-Cleaned "  [REMOVED] $($_.Name) from $key"
        }
    }

    # Winlogon Shell / Userinit hijack
    $WinlogonPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon"
    $Shell        = (Get-ItemProperty $WinlogonPath -Name "Shell"    -ErrorAction SilentlyContinue).Shell
    $Userinit     = (Get-ItemProperty $WinlogonPath -Name "Userinit" -ErrorAction SilentlyContinue).Userinit
    if ($Shell -and $Shell -notmatch '^explorer\.exe$') {
        Log-Issue "  [WINLOGON HIJACK] Shell = $Shell"
        Set-ItemProperty $WinlogonPath -Name "Shell" -Value "explorer.exe" -Force -ErrorAction SilentlyContinue
        Log-Cleaned "  [RESTORED] Shell reset to explorer.exe"
    }
    if ($Userinit -and $Userinit -notmatch '(?i)^C:\\Windows\\system32\\userinit\.exe,?$') {
        Log-Issue "  [WINLOGON HIJACK] Userinit = $Userinit"
        Set-ItemProperty $WinlogonPath -Name "Userinit" -Value "C:\Windows\system32\userinit.exe," -Force -ErrorAction SilentlyContinue
        Log-Cleaned "  [RESTORED] Userinit reset to default"
    }

    # IFEO debugger hijack
    $IFEOPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options"
    if (Test-Path $IFEOPath) {
        Get-ChildItem $IFEOPath | ForEach-Object {
            $debugger = (Get-ItemProperty $_.PSPath -Name "Debugger" -ErrorAction SilentlyContinue).Debugger
            if ($debugger -and $debugger -notmatch '(?i)(vsjitdebugger|ntsd|cdb|windbg)') {
                Log-Issue "  [IFEO HIJACK] $($_.PSChildName) -> $debugger"
                Remove-ItemProperty -Path $_.PSPath -Name "Debugger" -Force -ErrorAction SilentlyContinue
                Log-Cleaned "  [REMOVED] IFEO hijack on $($_.PSChildName)"
            }
        }
    }

    # AppInit_DLLs
    $AppInitPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows"
    $AppInitDLLs = (Get-ItemProperty $AppInitPath -Name "AppInit_DLLs" -ErrorAction SilentlyContinue).AppInit_DLLs
    if ($AppInitDLLs -and $AppInitDLLs.Trim() -ne "") {
        Log-Issue "  [APPINIT DLL INJECTION] $AppInitDLLs"
        Set-ItemProperty $AppInitPath -Name "AppInit_DLLs"      -Value "" -Force -ErrorAction SilentlyContinue
        Set-ItemProperty $AppInitPath -Name "LoadAppInit_DLLs"  -Value 0  -Force -ErrorAction SilentlyContinue
        Log-Cleaned "  [CLEARED] AppInit_DLLs"
    }

    Log "  Registry phase complete." "Green"
}

function Phase-ScheduledTasks {
    Log-Section "PHASE 4 — SCHEDULED TASK AUDIT & CLEANUP"

    $TaskPattern = '(?i)(\\temp\\|\\appdata\\|mshta|wscript|cscript|\.vbs|\.js[''"\s]|powershell.*bypass|powershell.*hidden|powershell.*encoded|regsvr32|rundll32.*http|cmd.*\/c.*http|certutil|bitsadmin|curl.*http|wget.*http)'

    $SuspiciousTasks = Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
        $actions = ($_.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments)" }) -join " "
        ($_.RegistrationInfo.Date -gt (Get-Date).AddDays(-14)) -or
        ($actions -match $TaskPattern) -or
        ($_.TaskPath -match '(?i)(\\temp\\|temp$)')
    }

    if ($SuspiciousTasks) {
        foreach ($task in $SuspiciousTasks) {
            $actions = ($task.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments)" }) -join " | "
            Log-Issue "  [SUSPECT TASK] $($task.TaskName)"
            Log-Raw "    Path   : $($task.TaskPath)"
            Log-Raw "    Actions: $actions"
            Log-Raw "    Created: $($task.RegistrationInfo.Date)"
            Log-Raw "    Author : $($task.RegistrationInfo.Author)"
            Disable-ScheduledTask -TaskName $task.TaskName -TaskPath $task.TaskPath -ErrorAction SilentlyContinue | Out-Null
            Unregister-ScheduledTask -TaskName $task.TaskName -TaskPath $task.TaskPath -Confirm:$false -ErrorAction SilentlyContinue
            Log-Cleaned "  [REMOVED] Task: $($task.TaskName)"
        }
    } else {
        Log "  No suspicious scheduled tasks detected." "Green"
    }
}

function Phase-FileSystemScan {
    Log-Section "PHASE 5 — FILESYSTEM THREAT SCAN"

    $ScanDirs = @(
        $env:TEMP,
        "$env:LOCALAPPDATA\Temp",
        "$env:APPDATA",
        "$env:USERPROFILE\Downloads",
        "$env:USERPROFILE\Documents",
        "C:\ProgramData",
        "C:\Users\Public",
        "C:\Windows\Temp"
    )

    $ScriptExtensions = @("*.vbs","*.js","*.jse","*.wsh","*.wsf","*.hta","*.bat","*.ps1","*.pif","*.scr","*.lnk","*.cmd")

    foreach ($dir in $ScanDirs) {
        if (-not (Test-Path $dir)) { continue }
        Log "  Scanning: $dir" "DarkGray"

        Get-ChildItem -Path $dir -Include $ScriptExtensions -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.Name -match $Global:MalwareNamePattern) {
                Log-Issue "  [MALWARE NAMED FILE] $($_.FullName)"
                Copy-Item $_.FullName "$Global:LogDir\FLAGGED_$($_.Name)" -Force -ErrorAction SilentlyContinue
                Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue
                Log-Cleaned "  [DELETED] $($_.FullName)"
            } elseif ($_.Extension -in @(".vbs",".jse",".wsh",".wsf",".hta",".pif",".scr")) {
                $content = Get-Content $_.FullName -Raw -ErrorAction SilentlyContinue
                if ($content -match $Global:MalwareContentPattern) {
                    Log-Issue "  [MALICIOUS CONTENT] $($_.FullName)"
                    Copy-Item $_.FullName "$Global:LogDir\FLAGGED_CONTENT_$($_.Name)" -Force -ErrorAction SilentlyContinue
                    Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue
                    Log-Cleaned "  [DELETED] $($_.FullName)"
                } else {
                    Log "  [SUSPICIOUS SCRIPT] $($_.FullName)" "Yellow" "WARN"
                }
            }
        }

        Get-ChildItem -Path $dir -Filter "*.exe" -Recurse -ErrorAction SilentlyContinue | Where-Object {
            $_.Name -match $Global:MalwareNamePattern
        } | ForEach-Object {
            Log-Issue "  [SUSPECT EXE] $($_.FullName)"
            Copy-Item $_.FullName "$Global:LogDir\SUSPECT_EXE_$($_.Name)" -Force -ErrorAction SilentlyContinue
        }
    }

    # Hidden executables in profile root
    Get-ChildItem -Path $env:USERPROFILE -Force -ErrorAction SilentlyContinue | Where-Object {
        $_.Attributes -match "Hidden" -and $_.Extension -in @(".exe",".dll",".bat",".ps1",".vbs",".js",".hta")
    } | ForEach-Object {
        Log-Issue "  [HIDDEN EXEC] $($_.FullName)"
        Copy-Item $_.FullName "$Global:LogDir\HIDDEN_$($_.Name)" -Force -ErrorAction SilentlyContinue
        Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue
        Log-Cleaned "  [DELETED] $($_.FullName)"
    }

    Log "  Filesystem scan complete." "Green"
}

function Phase-HostsDNS {
    Log-Section "PHASE 6 — HOSTS FILE & DNS INTEGRITY"

    $HostsFile    = "C:\Windows\System32\drivers\etc\hosts"
    $HostsContent = Get-Content $HostsFile -ErrorAction SilentlyContinue

    $HostsContent | Where-Object { $_ -notmatch '^\s*#' -and $_ -match '\S' } | ForEach-Object {
        if ($_ -notmatch '(?i)(^\s*127\.0\.0\.1\s+localhost|^\s*::1\s+localhost)') {
            Log-Issue "  [NON-STANDARD HOSTS ENTRY] $_"
        }
    }

    Copy-Item $HostsFile "$Global:LogDir\hosts_original.bak" -Force -ErrorAction SilentlyContinue
    $CleanHosts = @"
# Windows hosts file
# Restored by Deep File Root Recovery Tools v4.0
# Iron Will Interactive | I.W.I
# $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')

127.0.0.1       localhost
::1             localhost
"@
    Set-Content -Path $HostsFile -Value $CleanHosts -Force -ErrorAction SilentlyContinue
    Log-Cleaned "  [RESTORED] Clean hosts file written"

    ipconfig /flushdns  | Out-Null
    netsh winsock reset | Out-Null
    netsh int ip reset  | Out-Null
    Log-Cleaned "  [DONE] DNS flushed, Winsock + IP stack reset"

    $KnownGoodDNS = '^(8\.8\.|8\.8\.4\.|1\.1\.1\.|1\.0\.0\.|9\.9\.9\.|149\.112\.|208\.67\.|192\.168\.|10\.|172\.(1[6-9]|2\d|3[01])\.|127\.)'
    Get-DnsClientServerAddress -ErrorAction SilentlyContinue | Where-Object { $_.ServerAddresses.Count -gt 0 } | ForEach-Object {
        foreach ($dns in $_.ServerAddresses) {
            if ($dns -notmatch $KnownGoodDNS) {
                Log-Issue "  [UNUSUAL DNS] Interface: $($_.InterfaceAlias) | DNS: $dns"
            }
        }
    }
}

function Phase-Services {
    Log-Section "PHASE 7 — WINDOWS SERVICE AUDIT"

    Get-CimInstance Win32_Service -ErrorAction SilentlyContinue | Where-Object {
        $_.PathName -and (
            $_.PathName -match $Global:SuspiciousPatterns -or
            ($_.StartMode -eq "Auto" -and $_.PathName -match '(?i)(\\temp\\|\\appdata\\|\\users\\public\\)')
        )
    } | ForEach-Object {
        Log-Issue "  [SUSPECT SERVICE] $($_.Name) | $($_.PathName)"
        Stop-Service  -Name $_.Name -Force -ErrorAction SilentlyContinue
        Set-Service   -Name $_.Name -StartupType Disabled -ErrorAction SilentlyContinue
        Log-Cleaned "  [DISABLED] Service: $($_.Name)"
    }

    Log "  Service audit complete." "Green"
}

function Phase-BrowserExtensions {
    Log-Section "PHASE 8 — BROWSER EXTENSION AUDIT"

    $Browsers = @{
        "Chrome" = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Extensions"
        "Edge"   = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Extensions"
        "Brave"  = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\Default\Extensions"
    }

    foreach ($browser in $Browsers.Keys) {
        $extPath = $Browsers[$browser]
        if (-not (Test-Path $extPath)) { continue }
        Log "  Auditing $browser extensions..." "Yellow"

        Get-ChildItem -Path $extPath -Recurse -Filter "manifest.json" -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                $manifest = Get-Content $_.FullName -Raw -ErrorAction SilentlyContinue | ConvertFrom-Json -ErrorAction SilentlyContinue
                if ($manifest) {
                    $perms   = ($manifest.permissions -join ", ")
                    $extName = if ($manifest.name) { $manifest.name } else { "Unknown" }
                    if ($perms -match '(?i)(<all_urls>|nativeMessaging|debugger)') {
                        Log-Issue "  [$browser HIGH-RISK EXT] '$extName' | Perms: $perms"
                    } elseif ($perms -match '(?i)(tabs|webRequest|cookies|history|downloads)') {
                        Log "  [$browser EXT FLAGGED] '$extName' | Perms: $perms" "Yellow" "WARN"
                    }
                }
            } catch {}
        }
    }
}

function Phase-DefenderScan {
    Log-Section "PHASE 9 — WINDOWS DEFENDER FORCE SCAN"

    Log "  Updating Defender signatures..." "Yellow"
    Update-MpSignature -ErrorAction SilentlyContinue
    Log "  Triggering Quick Scan (background)..." "Yellow"
    Start-MpScan -ScanType QuickScan -ErrorAction SilentlyContinue
    Log-Cleaned "  Defender scan launched. Check Windows Security for results."

    $mpStatus = Get-MpComputerStatus -ErrorAction SilentlyContinue
    if ($mpStatus) {
        if (-not $mpStatus.AntivirusEnabled) {
            Log-Issue "  [WARNING] Defender AV DISABLED — attempting re-enable..."
            Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction SilentlyContinue
        }
        Log-Raw "  AV Enabled    : $($mpStatus.AntivirusEnabled)"
        Log-Raw "  RealTime Prot : $($mpStatus.RealTimeProtectionEnabled)"
        Log-Raw "  Def Updated   : $($mpStatus.AntivirusSignatureLastUpdated)"
    }
}

function Phase-SystemRepair {
    Log-Section "PHASE 10 — SYSTEM FILE INTEGRITY REPAIR"

    Log "  Running DISM /RestoreHealth (5-15 min)..." "Yellow"
    $dismResult = dism /online /cleanup-image /restorehealth 2>&1
    $dismResult | Set-Content -Path "$Global:LogDir\dism_output.txt" -Encoding UTF8
    Log-Cleaned "  DISM complete. See dism_output.txt"

    Log "  Running SFC /scannow..." "Yellow"
    $sfcResult = sfc /scannow 2>&1
    $sfcResult | Set-Content -Path "$Global:LogDir\sfc_output.txt" -Encoding UTF8
    Log-Cleaned "  SFC complete. See sfc_output.txt"
}

function Phase-TempPurge {
    Log-Section "PHASE 11 — TEMP & CACHE PURGE"

    $TempPaths = @(
        $env:TEMP,
        $env:TMP,
        "C:\Windows\Temp",
        "$env:LOCALAPPDATA\Temp",
        "$env:USERPROFILE\AppData\Local\Microsoft\Windows\INetCache",
        "$env:USERPROFILE\AppData\Local\Microsoft\Windows\WebCache",
        "$env:USERPROFILE\AppData\Local\Temp"
    )

    foreach ($p in $TempPaths) {
        if (Test-Path $p) {
            $count = (Get-ChildItem $p -Recurse -Force -ErrorAction SilentlyContinue).Count
            Get-ChildItem -Path $p -Recurse -Force -ErrorAction SilentlyContinue |
                Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            Log-Cleaned "  [CLEARED] $p ($count items removed)"
        }
    }

    $PrefetchPath = "C:\Windows\Prefetch"
    if (Test-Path $PrefetchPath) {
        Get-ChildItem $PrefetchPath -Filter "*.pf" -ErrorAction SilentlyContinue |
            Remove-Item -Force -ErrorAction SilentlyContinue
        Log-Cleaned "  [CLEARED] Prefetch cache"
    }
}

# ============================================================
# FINAL REPORT WRITER
# ============================================================
function Write-FinalReport {
    param([string[]]$PhasesRun)

    $endTime = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $reportPath = "$Global:LogDir\IWI_Recovery_Report.txt"

    $summary = @"

========================================================================
  RECOVERY SUMMARY
  Iron Will Interactive | I.W.I
  Completed : $endTime
========================================================================

  Phases Run    : $($PhasesRun -join ', ')
  Threats Found : $Global:IssuesFound
  Items Cleaned : $Global:ItemsCleaned

  EVIDENCE FILES IN LOG FOLDER:
    - IWI_Recovery_Report.txt  (this file — full session log)
    - INJECTED_*.js.txt        (captured Discord injection code)
    - FLAGGED_*                (malicious scripts captured before delete)
    - SUSPECT_EXE_*            (suspicious executables copied for review)
    - HIDDEN_*                 (hidden executable copies)
    - SUSPECT_DLL_*            (unexpected DLLs from Discord folders)
    - hosts_original.bak       (your original hosts file backup)
    - dism_output.txt          (DISM repair log)
    - sfc_output.txt           (System File Checker log)

  LOG FOLDER:
    $Global:LogDir

  NEXT STEPS:
    1. REBOOT your PC immediately
    2. Reinstall Discord: https://discord.com/download
    3. CHANGE ALL PASSWORDS - tokens may have been stolen
    4. Review flagged evidence files above
    5. Check Windows Security for Defender scan results

========================================================================
  Deep File Root Recovery Tools v4.0 | Iron Will Interactive | I.W.I
========================================================================
"@

    Add-Content -Path $reportPath -Value $summary -Encoding UTF8
    return $reportPath
}

# ============================================================
# RUN ALL PHASES (Full Clean)
# ============================================================
function Run-FullClean {
    Write-Host "`n  [!] Creating system restore point before proceeding..." -ForegroundColor Yellow
    $rpResult = Create-RestorePoint "IWI Deep Recovery Tools - Pre-Full-Clean $(Get-Date -f 'yyyyMMdd_HHmmss')"
    if ($rpResult) {
        Write-Host "  [+] Restore point created successfully. Continuing..." -ForegroundColor Green
    } else {
        Write-Host "  [!] Restore point skipped. Continuing with clean..." -ForegroundColor Yellow
    }
    Start-Sleep -Seconds 1

    Phase-KillProcesses
    Phase-DiscordPurge
    Phase-RegistryCleanup
    Phase-ScheduledTasks
    Phase-FileSystemScan
    Phase-HostsDNS
    Phase-Services
    Phase-BrowserExtensions
    Phase-DefenderScan
    Phase-SystemRepair
    Phase-TempPurge

    $report = Write-FinalReport -PhasesRun @("1-Kill","2-Discord","3-Registry","4-Tasks","5-Files","6-Hosts","7-Services","8-Browser","9-Defender","10-SFC","11-Temp")

    Write-Host ""
    Write-Host "  ================================================================" -ForegroundColor Green
    Write-Host "   FULL CLEAN COMPLETE  |  Iron Will Interactive | I.W.I         " -ForegroundColor White
    Write-Host "   Issues Found  : $Global:IssuesFound" -ForegroundColor Red
    Write-Host "   Items Cleaned : $Global:ItemsCleaned" -ForegroundColor Green
    Write-Host "   Report        : $report" -ForegroundColor Cyan
    Write-Host "  ================================================================" -ForegroundColor Green
    Write-Host ""

    Start-Process explorer.exe $Global:LogDir
}

# ============================================================
# MENU SYSTEM
# ============================================================
function Show-Menu {
    Show-Banner
    Write-Host "  Log session: $Global:LogDir" -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "  ┌─────────────────────────────────────────────────────────┐" -ForegroundColor DarkCyan
    Write-Host "  │                    MAIN MENU                            │" -ForegroundColor Cyan
    Write-Host "  ├─────────────────────────────────────────────────────────┤" -ForegroundColor DarkCyan
    Write-Host "  │  [1]  Full System Clean (All Phases + Restore Point)    │" -ForegroundColor White
    Write-Host "  │  [2]  Create Restore Point Only                         │" -ForegroundColor White
    Write-Host "  ├─────────────────────────────────────────────────────────┤" -ForegroundColor DarkCyan
    Write-Host "  │               INDIVIDUAL PHASES                         │" -ForegroundColor DarkGray
    Write-Host "  ├─────────────────────────────────────────────────────────┤" -ForegroundColor DarkCyan
    Write-Host "  │  [3]  Kill Malicious Processes                          │" -ForegroundColor Yellow
    Write-Host "  │  [4]  Discord Deep Purge                                │" -ForegroundColor Yellow
    Write-Host "  │  [5]  Registry Persistence Cleanup                      │" -ForegroundColor Yellow
    Write-Host "  │  [6]  Scheduled Task Audit & Removal                    │" -ForegroundColor Yellow
    Write-Host "  │  [7]  Filesystem Threat Scan                            │" -ForegroundColor Yellow
    Write-Host "  │  [8]  Hosts File & DNS Repair                           │" -ForegroundColor Yellow
    Write-Host "  │  [9]  Windows Service Audit                             │" -ForegroundColor Yellow
    Write-Host "  │  [10] Browser Extension Audit                           │" -ForegroundColor Yellow
    Write-Host "  │  [11] Force Defender Update & Scan                      │" -ForegroundColor Yellow
    Write-Host "  │  [12] System File Repair (DISM + SFC)                   │" -ForegroundColor Yellow
    Write-Host "  │  [13] Temp & Cache Purge                                │" -ForegroundColor Yellow
    Write-Host "  ├─────────────────────────────────────────────────────────┤" -ForegroundColor DarkCyan
    Write-Host "  │  [V]  View Log File                                     │" -ForegroundColor DarkGray
    Write-Host "  │  [O]  Open Log Folder                                   │" -ForegroundColor DarkGray
    Write-Host "  │  [R]  Generate Final Report                             │" -ForegroundColor DarkGray
    Write-Host "  │  [X]  Exit                                              │" -ForegroundColor DarkGray
    Write-Host "  └─────────────────────────────────────────────────────────┘" -ForegroundColor DarkCyan
    Write-Host ""
    Write-Host "  Issues Found: $Global:IssuesFound   Items Cleaned: $Global:ItemsCleaned" -ForegroundColor DarkGray
    Write-Host ""
}

function Pause-Menu {
    Write-Host ""
    Write-Host "  Press any key to return to menu..." -ForegroundColor DarkGray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
}

# ============================================================
# ENTRY POINT
# ============================================================
Init-Logging

Log-Raw "========================================================================"
Log-Raw "  Deep File Root Recovery Tools  v4.0"
Log-Raw "  Iron Will Interactive | I.W.I"
Log-Raw "  Session : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Log-Raw "  User    : $env:USERNAME"
Log-Raw "  Host    : $env:COMPUTERNAME"
Log-Raw "  OS      : $((Get-CimInstance Win32_OperatingSystem).Caption)"
Log-Raw "========================================================================"

$running = $true
while ($running) {
    Show-Menu
    Write-Host -NoNewline "  Enter choice: " -ForegroundColor White
    $choice = (Read-Host).Trim().ToUpper()

    switch ($choice) {
        "1"  {
            Write-Host ""
            Write-Host "  [!] FULL CLEAN will run all 11 phases and create a restore point." -ForegroundColor Yellow
            Write-Host -NoNewline "  Continue? (Y/N): " -ForegroundColor White
            $confirm = (Read-Host).Trim().ToUpper()
            if ($confirm -eq "Y") {
                Run-FullClean
                Pause-Menu
            }
        }
        "2"  {
            Write-Host ""
            Create-RestorePoint "IWI Deep Recovery Tools - Manual Snapshot $(Get-Date -f 'yyyyMMdd_HHmmss')"
            Pause-Menu
        }
        "3"  { Phase-KillProcesses;      Pause-Menu }
        "4"  { Phase-DiscordPurge;       Pause-Menu }
        "5"  { Phase-RegistryCleanup;    Pause-Menu }
        "6"  { Phase-ScheduledTasks;     Pause-Menu }
        "7"  { Phase-FileSystemScan;     Pause-Menu }
        "8"  { Phase-HostsDNS;           Pause-Menu }
        "9"  { Phase-Services;           Pause-Menu }
        "10" { Phase-BrowserExtensions;  Pause-Menu }
        "11" { Phase-DefenderScan;       Pause-Menu }
        "12" { Phase-SystemRepair;       Pause-Menu }
        "13" { Phase-TempPurge;          Pause-Menu }
        "V"  {
            if (Test-Path $Global:LogFile) {
                notepad.exe $Global:LogFile
            } else {
                Write-Host "  No log file found yet." -ForegroundColor Red
                Pause-Menu
            }
        }
        "O"  { Start-Process explorer.exe $Global:LogDir }
        "R"  {
            $report = Write-FinalReport -PhasesRun @("Manual Report Request")
            Write-Host "  Report written to: $report" -ForegroundColor Green
            notepad.exe $report
            Pause-Menu
        }
        "X"  {
            $report = Write-FinalReport -PhasesRun @("Session End")
            Write-Host ""
            Write-Host "  ================================================================" -ForegroundColor Cyan
            Write-Host "   Deep File Root Recovery Tools  v4.0  |  I.W.I               " -ForegroundColor White
            Write-Host "   Issues Found  : $Global:IssuesFound" -ForegroundColor $(if ($Global:IssuesFound -gt 0) { "Red" } else { "Green" })
            Write-Host "   Items Cleaned : $Global:ItemsCleaned" -ForegroundColor Green
            Write-Host "   Full Report   : $report" -ForegroundColor Cyan
            Write-Host "  ================================================================" -ForegroundColor Cyan
            Write-Host ""
            $running = $false
        }
        default {
            Write-Host "  Invalid option. Please try again." -ForegroundColor Red
            Start-Sleep -Seconds 1
        }
    }
}