# Installs WiFiMerger on Windows. In PowerShell:
#
#   irm https://raw.githubusercontent.com/danishgitt/wifimerger/main/install.ps1 | iex
#
# Uninstall:
#   irm https://raw.githubusercontent.com/danishgitt/wifimerger/main/install.ps1 | iex  # or run with -Uninstall
#
# Downloads the newest installer into your Downloads folder and runs it with its progress window
# showing; it asks for admin rights itself. Then starts the tray.
# Environment overrides:
#   $env:WIFIMERGER_REPO     = 'owner/repo' (default: danishgitt/wifimerger)
#   $env:WIFIMERGER_NO_START = '1'          (skip starting the tray after install)
param(
    [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$repo = if ($env:WIFIMERGER_REPO) { $env:WIFIMERGER_REPO } else { 'danishgitt/wifimerger' }
$dir  = Join-Path $env:ProgramFiles 'WiFiMerger'

if ($Uninstall) {
    $cli = Join-Path $dir 'wifimerger.exe'
    $unins = Join-Path $dir 'unins000.exe'
    if (Test-Path $cli) {
        & $cli quit 2>$null
        & $cli autostart off 2>$null
    }
    if (Test-Path $unins) {
        Write-Host '==> Uninstalling WiFiMerger...'
        Start-Process $unins '/SILENT' -Verb RunAs -Wait
    } elseif (Test-Path $dir) {
        Write-Host "==> Removing $dir (portable install)..."
        Remove-Item $dir -Recurse -Force
    } else {
        Write-Host '==> WiFiMerger is not installed.'
    }
    exit 0
}

$url = "https://github.com/$repo/releases/latest/download/wifimerger-setup.exe"
$setup = Join-Path $env:USERPROFILE 'Downloads\wifimerger-setup.exe'
New-Item -ItemType Directory -Force (Split-Path $setup) | Out-Null

$downloaded = $false
try {
    Write-Host "==> Downloading WiFiMerger from $url"
    Invoke-WebRequest $url -OutFile $setup -UseBasicParsing
    $downloaded = $true
} catch {
    Write-Warning "Release download unavailable ($($_.Exception.Message))."
}

if ($downloaded) {
    Write-Host '==> Installing (approve the admin prompt)'
    $p = Start-Process $setup -ArgumentList '/SILENT', '/NORESTART' -Wait -PassThru
    if ($p.ExitCode -ne 0) { throw "the installer failed (exit code $($p.ExitCode))" }
} elseif ((Get-Command go -ErrorAction SilentlyContinue) -and (Test-Path '.\cmd\wifimerger\main.go')) {
    Write-Host '==> Building WiFiMerger from local source...'
    New-Item -ItemType Directory -Force $dir | Out-Null
    go build -trimpath -ldflags '-s -w' -o (Join-Path $dir 'wifimerger.exe') .\cmd\wifimerger
    go build -trimpath -ldflags '-s -w -H=windowsgui -X main.defaultCmd=tray' -o (Join-Path $dir 'wifimerger-tray.exe') .\cmd\wifimerger
    if (Test-Path '.\scripts\fetch-wintun.ps1') {
        & '.\scripts\fetch-wintun.ps1' -OutDir $dir
    }
} else {
    throw "Could not download release from $url and no local Go source tree found."
}

$exe = Join-Path $dir 'wifimerger.exe'
if (Test-Path $exe) {
    Write-Host "==> Installed $(& $exe version)"
}
if ($env:WIFIMERGER_NO_START -eq '1') {
    Write-Host '==> Start it from the Start menu: WiFiMerger'
} else {
    $tray = Join-Path $dir 'wifimerger-tray.exe'
    if (Test-Path $tray) {
        Start-Process $tray
        Write-Host '==> Started: the icon is in the tray (maybe behind the ^ arrow next to the clock)'
    }
}
