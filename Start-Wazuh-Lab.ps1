# Starts the user's local Wazuh 5.0 lab in Docker Desktop/WSL2,
# starts the Windows and Kali Wazuh agent services, then opens the dashboard.
# No passwords, enrollment tokens, or certificates are stored in this script.

$ErrorActionPreference = 'Stop'

# ---- Lab-specific settings based on this PC's setup ----
$UbuntuDistro = 'Ubuntu-24.04'
$KaliDistro = 'kali-linux'
$UbuntuProject = '/home/CHANGE_ME/wazuh-docker/single-node'
$DashboardUrl = 'https://localhost'
$Containers = @(
    'single-node-wazuh.indexer',
    'single-node-wazuh.manager',
    'single-node-wazuh.dashboard'
)
$Wsl = Join-Path $env:WINDIR 'System32\wsl.exe'
$LogFile = Join-Path $PSScriptRoot 'Wazuh-Startup.log'

function Write-Log {
    param([string]$Message, [string]$Color = 'Gray')
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Write-Host $line -ForegroundColor $Color
    Add-Content -LiteralPath $LogFile -Value $line
}

# Docker control and Windows service startup require an elevated PowerShell.
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host 'Requesting Administrator permission (UAC)...' -ForegroundColor Yellow
    $argumentLine = '-NoProfile -File "{0}"' -f $PSCommandPath
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argumentLine
    exit
}

try {
    if ($UbuntuProject.Contains('CHANGE_ME')) {
        $linuxHome = (& $Wsl -d $UbuntuDistro --exec printenv HOME | Out-String).Trim()
        if ($LASTEXITCODE -ne 0) { throw 'Unable to resolve Ubuntu home directory.' }
        $UbuntuProject = "$linuxHome/wazuh-docker/single-node"
    }
    if ($UbuntuProject -notmatch '^/home/[A-Za-z0-9_.-]+/wazuh-docker/single-node$' -or $UbuntuProject.Contains('CHANGE_ME') -or $UbuntuProject.Contains('..')) {
        throw 'Set UbuntuProject to your Ubuntu home path before launch. See SETUP.md.'
    }
    "" | Set-Content -LiteralPath $LogFile
    Write-Log 'Starting Wazuh lab startup sequence.' 'Cyan'

    if (-not (Test-Path -LiteralPath $Wsl)) {
        throw "wsl.exe was not found at $Wsl"
    }

    # Confirm both expected WSL distributions exist.
    $installedDistros = @(& $Wsl --list --quiet 2>$null | ForEach-Object { ($_ -replace "`0", '').Trim() } | Where-Object { $_ })
    if ($LASTEXITCODE -ne 0) { throw 'Could not query installed WSL distributions.' }
    if ($installedDistros -notcontains $UbuntuDistro) { throw "WSL distro '$UbuntuDistro' was not found." }
    if ($installedDistros -notcontains $KaliDistro) { throw "WSL distro '$KaliDistro' was not found." }

    # Start Docker Desktop if it is not already running.
    $dockerProcess = Get-Process -Name 'Docker Desktop' -ErrorAction SilentlyContinue
    if (-not $dockerProcess) {
        $dockerCandidates = @(
            (Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'),
            (Join-Path $env:LOCALAPPDATA 'Programs\Docker\Docker\Docker Desktop.exe')
        )
        $dockerExe = $dockerCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
        if ($dockerExe) {
            Write-Log 'Launching Docker Desktop.' 'Cyan'
            Start-Process -FilePath $dockerExe | Out-Null
        } else {
            Write-Log 'Docker Desktop executable was not found in common install locations; checking whether the Docker engine is already available.' 'Yellow'
        }
    } else {
        Write-Log 'Docker Desktop is already running.' 'Green'
    }

    # Wait for the Docker engine through Ubuntu's WSL integration.
    Write-Log 'Waiting for Docker engine in Ubuntu WSL...' 'Cyan'
    $dockerReady = $false
    for ($i = 0; $i -lt 60; $i++) {
        & $Wsl -d $UbuntuDistro -u root --exec docker info *> $null
        if ($LASTEXITCODE -eq 0) {
            $dockerReady = $true
            break
        }
        Start-Sleep -Seconds 5
    }
    if (-not $dockerReady) {
        throw 'Docker engine did not become ready. Open Docker Desktop and check Settings > Resources > WSL Integration > Ubuntu-24.04.'
    }
    Write-Log 'Docker engine is ready.' 'Green'

    # Start the Wazuh single-node stack from the existing Ubuntu project directory.
    Write-Log "Starting Wazuh Compose stack from $UbuntuProject ..." 'Cyan'
    $composeCommand = "cd '$UbuntuProject' && docker compose up -d"
    & $Wsl -d $UbuntuDistro -u root --exec bash -lc $composeCommand
    if ($LASTEXITCODE -ne 0) { throw 'docker compose up -d failed. See the output above and Wazuh-Startup.log.' }

    # Wait until all three Wazuh containers report healthy.
    Write-Log 'Waiting for Wazuh indexer, manager, and dashboard to become healthy...' 'Cyan'
    $allHealthy = $false
    for ($attempt = 0; $attempt -lt 60; $attempt++) {
        $allHealthy = $true
        foreach ($container in $Containers) {
            $health = & $Wsl -d $UbuntuDistro -u root --exec docker inspect --format '{{.State.Health.Status}}' $container 2>$null
            $inspectExit = $LASTEXITCODE
            $healthText = (($health | Out-String).Trim())
            if ($inspectExit -ne 0 -or $healthText -ne 'healthy') {
                $allHealthy = $false
            }
        }
        if ($allHealthy) { break }
        Start-Sleep -Seconds 5
    }

    if ($allHealthy) {
        Write-Log 'All three Wazuh containers are healthy.' 'Green'
    } else {
        Write-Log 'Timed out waiting for every container to become healthy. Opening the dashboard anyway so you can inspect it.' 'Yellow'
        & $Wsl -d $UbuntuDistro -u root --exec bash -lc "cd '$UbuntuProject' && docker compose ps"
    }

    # Start the Windows agent service if installed.
    $windowsAgent = Get-Service -Name 'WazuhSvc' -ErrorAction SilentlyContinue
    if ($windowsAgent) {
        if ($windowsAgent.Status -ne 'Running') {
            Start-Service -Name 'WazuhSvc'
        }
        Write-Log 'Windows Wazuh Agent service is running.' 'Green'
    } else {
        Write-Log 'Windows Wazuh Agent service (WazuhSvc) was not found; skipping it.' 'Yellow'
    }

    # Boot Kali WSL and start its enabled Wazuh agent service.
    Write-Log 'Starting Kali WSL and its Wazuh Agent service...' 'Cyan'
    & $Wsl -d $KaliDistro -u root --exec systemctl start wazuh-agent
    if ($LASTEXITCODE -eq 0) {
        $kaliAgentState = & $Wsl -d $KaliDistro -u root --exec systemctl is-active wazuh-agent 2>$null
        if ((($kaliAgentState | Out-String).Trim()) -eq 'active') {
            Write-Log 'Kali Wazuh Agent service is active.' 'Green'
        } else {
            Write-Log 'Kali Wazuh Agent start was requested, but systemctl did not report active. Check the Kali agent log.' 'Yellow'
        }
    } else {
        Write-Log 'Could not start Kali Wazuh Agent. Check that Kali WSL systemd and the wazuh-agent service are available.' 'Yellow'
    }

    Write-Log "Opening Wazuh Dashboard: $DashboardUrl" 'Cyan'
    Start-Process $DashboardUrl
    Write-Log 'Startup sequence finished. Agent status can take a short time to refresh in the dashboard.' 'Green'
}
catch {
    Write-Log ("ERROR: " + $_.Exception.Message) 'Red'
    Write-Host 'Check the details above and in Wazuh-Startup.log.' -ForegroundColor Yellow
}

Write-Host ''
Write-Host "Log file: $LogFile" -ForegroundColor Gray
Read-Host 'Press Enter to close this window'


