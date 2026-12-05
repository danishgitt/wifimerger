# Installs WiFiMerger on Windows. In PowerShell:
#
#   irm https://raw.githubusercontent.com/danishgitt/wifimerger/main/install.ps1 | iex
#
# Uninstall:
#   irm https://raw.githubusercontent.com/danishgitt/wifimerger/main/install.ps1 -OutFile $env:TEMP\wm-inst.ps1; & $env:TEMP\wm-inst.ps1 -Uninstall
#
# Environment overrides:
#   $env:WIFIMERGER_REPO     = 'owner/repo' (default: danishgitt/wifimerger)
#   $env:WIFIMERGER_NO_START = '1'          (skip starting the tray after install)
param(
    [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Ensure TLS 1.2 is enabled on Windows PowerShell 5.1 for GitHub HTTPS downloads.
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

$repo = if ($env:WIFIMERGER_REPO) { $env:WIFIMERGER_REPO } else { 'danishgitt/wifimerger' }
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$dir = if ($isAdmin) { Join-Path $env:ProgramFiles 'WiFiMerger' } else { Join-Path $env:LOCALAPPDATA 'Programs\WiFiMerger' }

function Stop-RunningWiFiMerger([string]$InstallDir) {
    $cli = Join-Path $InstallDir 'wifimerger.exe'
    if (Test-Path $cli) {
        try { & $cli quit 2>$null | Out-Null } catch {}
    }
    Get-Process -Name 'wifimerger-tray', 'wifimerger' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

if ($Uninstall) {
    foreach ($candidate in @((Join-Path $env:ProgramFiles 'WiFiMerger'), (Join-Path $env:LOCALAPPDATA 'Programs\WiFiMerger'))) {
        if (-not (Test-Path $candidate)) { continue }
        Stop-RunningWiFiMerger $candidate
        $cli = Join-Path $candidate 'wifimerger.exe'
        if (Test-Path $cli) { try { & $cli autostart off 2>$null | Out-Null } catch {} }
        $unins = Join-Path $candidate 'unins000.exe'
        if (Test-Path $unins) {
            Write-Host '==> Uninstalling WiFiMerger...'
            Start-Process $unins '/SILENT' -Verb RunAs -Wait
        } else {
            Write-Host "==> Removing $candidate..."
            Remove-Item $candidate -Recurse -Force
        }
    }
    $shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'WiFiMerger.lnk'
    if (Test-Path $shortcut) { Remove-Item $shortcut -Force -ErrorAction SilentlyContinue }
    Write-Host '==> WiFiMerger uninstalled.'
    exit 0
}

function Add-ToUserPath([string]$TargetDir) {
    $scope = if ($isAdmin) { 'Machine' } else { 'User' }
    $current = [Environment]::GetEnvironmentVariable('Path', $scope)
    if (-not $current) { $current = '' }
    $parts = $current -split ';' | Where-Object { $_ }
    if ($parts -notcontains $TargetDir) {
        [Environment]::SetEnvironmentVariable('Path', (($parts + $TargetDir) -join ';'), $scope)
    }
    if (($env:Path -split ';') -notcontains $TargetDir) {
        $env:Path = "$TargetDir;$env:Path"
    }
}

function New-StartMenuShortcut([string]$TargetDir) {
    try {
        $programs = if ($isAdmin) { [Environment]::GetFolderPath('CommonPrograms') } else { [Environment]::GetFolderPath('Programs') }
        $lnkPath = Join-Path $programs 'WiFiMerger.lnk'
        $shell = New-Object -ComObject WScript.Shell
        $sc = $shell.CreateShortcut($lnkPath)
        $sc.TargetPath = Join-Path $TargetDir 'wifimerger-tray.exe'
        $sc.WorkingDirectory = $TargetDir
        $sc.Description = 'WiFiMerger — Use all your network adapters at once'
        $ico = Join-Path $TargetDir 'wifimerger.ico'
        if (Test-Path $ico) { $sc.IconLocation = $ico }
        $sc.Save()
    } catch {
        Write-Warning "Could not create Start Menu shortcut: $($_.Exception.Message)"
    }
}

$setupUrl = "https://github.com/$repo/releases/latest/download/wifimerger-setup.exe"
$zipUrl   = "https://github.com/$repo/releases/latest/download/wifimerger-portable.zip"
$downloads = Join-Path $env:USERPROFILE 'Downloads'
New-Item -ItemType Directory -Force $downloads | Out-Null

$installed = $false

# 1) Try Inno Setup installer if published on the release.
$setup = Join-Path $downloads 'wifimerger-setup.exe'
try {
    Write-Host "==> Checking setup installer at $setupUrl"
    Invoke-WebRequest $setupUrl -OutFile $setup -UseBasicParsing
    Write-Host '==> Installing (approve the admin prompt if shown)'
    $p = Start-Process $setup -ArgumentList '/SILENT', '/NORESTART' -Wait -PassThru
    if ($p.ExitCode -ne 0) { throw "the installer failed (exit code $($p.ExitCode))" }
    $installed = $true
} catch {
    Remove-Item $setup -Force -ErrorAction SilentlyContinue
}

# 2) Otherwise install from the portable zip release into $dir.
if (-not $installed) {
    $zip = Join-Path $downloads 'wifimerger-portable.zip'
    try {
        Write-Host "==> Downloading WiFiMerger portable package from $zipUrl"
        Invoke-WebRequest $zipUrl -OutFile $zip -UseBasicParsing
        Stop-RunningWiFiMerger $dir
        New-Item -ItemType Directory -Force $dir | Out-Null
        Expand-Archive -Path $zip -DestinationPath $dir -Force
        Add-ToUserPath $dir
        New-StartMenuShortcut $dir
        $installed = $true
    } catch {
        Write-Warning "Release download unavailable ($($_.Exception.Message))."
    }
}

# 3) Fallback: build from local Go source or clone from GitHub if Go + Git are available.
if (-not $installed) {
    $hasGo = [bool](Get-Command go -ErrorAction SilentlyContinue)
    $srcDir = $null
    if ($hasGo -and (Test-Path '.\cmd\wifimerger\main.go')) {
        $srcDir = (Get-Location).Path
    } elseif ($hasGo -and (Get-Command git -ErrorAction SilentlyContinue)) {
        $srcDir = Join-Path $env:TEMP 'wifimerger-src'
        if (Test-Path $srcDir) { Remove-Item $srcDir -Recurse -Force -ErrorAction SilentlyContinue }
        Write-Host "==> Cloning https://github.com/$repo.git to build from source..."
        git clone --depth 1 "https://github.com/$repo.git" $srcDir | Out-Null
    }
    if ($srcDir -and (Test-Path (Join-Path $srcDir 'cmd\wifimerger\main.go'))) {
        Write-Host '==> Building WiFiMerger from source...'
        Push-Location $srcDir
        try {
            Stop-RunningWiFiMerger $dir
            New-Item -ItemType Directory -Force $dir | Out-Null
            go build -trimpath -ldflags '-s -w' -o (Join-Path $dir 'wifimerger.exe') .\cmd\wifimerger
            go build -trimpath -ldflags '-s -w -H=windowsgui -X main.defaultCmd=tray' -o (Join-Path $dir 'wifimerger-tray.exe') .\cmd\wifimerger
            if (Test-Path '.\scripts\fetch-wintun.ps1') {
                & '.\scripts\fetch-wintun.ps1' -OutDir $dir
            }
            Add-ToUserPath $dir
            New-StartMenuShortcut $dir
            $installed = $true
        } finally {
            Pop-Location
        }
    }
}

if (-not $installed) {
    throw "Could not download a release from https://github.com/$repo/releases and Go/Git were not available for a source build."
}

$exe = Join-Path $dir 'wifimerger.exe'
Write-Host "==> WiFiMerger installed to $dir"
if (Test-Path $exe) {
    try {
        Write-Host "==> Installed $(& $exe version)"
    } catch {
        Write-Warning "Installed binaries to $dir, but Windows Application Control / SmartScreen blocked executing unsigned '$exe'. Right-click -> Run anyway or sign the binary."
    }
}

if ($env:WIFIMERGER_NO_START -eq '1') {
    Write-Host '==> Start it from the Start menu: WiFiMerger'
} else {
    $tray = Join-Path $dir 'wifimerger-tray.exe'
    if (Test-Path $tray) {
        try {
            Start-Process $tray
            Write-Host '==> Started: the icon is in the tray (maybe behind the ^ arrow next to the clock)'
        } catch {
            Write-Warning "Could not auto-start wifimerger-tray.exe ($($_.Exception.Message))."
        }
    }
}
