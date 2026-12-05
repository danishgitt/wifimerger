# Syncs upstream changes from https://github.com/net-merge/net-merge into the local WiFiMerger branch.
# Usage:
#   scripts\sync-upstream.ps1              # fetch & preview/merge upstream/main
#   scripts\sync-upstream.ps1 -CheckOnly   # fetch & show incoming commits without merging
param(
    [switch]$CheckOnly,
    [string]$Remote = 'upstream',
    [string]$UpstreamBranch = 'main'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

if (-not (git remote | Select-String -SimpleMatch -Quiet $Remote)) {
    Write-Host "==> Adding remote $Remote -> https://github.com/net-merge/net-merge.git"
    git remote add $Remote https://github.com/net-merge/net-merge.git
}

Write-Host "==> Fetching $Remote/$UpstreamBranch..."
git fetch $Remote $UpstreamBranch

$ahead = git log --oneline "HEAD..$Remote/$UpstreamBranch"
if (-not $ahead) {
    Write-Host '==> Already up to date with upstream.'
    exit 0
}

Write-Host '==> New upstream commits available:'
$ahead | ForEach-Object { Write-Host "  $_" }

if ($CheckOnly) {
    Write-Host '==> CheckOnly mode: no merge performed.'
    exit 0
}

if (git status --porcelain) {
    throw 'Working tree has uncommitted changes. Commit or stash them before merging upstream.'
}

Write-Host "==> Merging $Remote/$UpstreamBranch..."
$ErrorActionPreference = 'Continue'
git merge --no-edit "$Remote/$UpstreamBranch"
$rc = $LASTEXITCODE
$ErrorActionPreference = 'Stop'

if ($rc -ne 0) {
    Write-Warning 'Merge conflicts detected. Resolve conflicts (keeping WiFiMerger identity & MIT attribution in LICENSE), run `go vet ./...`, then `git commit`.'
    exit $rc
}

Write-Host '==> Running go vet across platforms...'
go vet ./...
$env:GOOS = 'linux'; go vet ./...
$env:GOOS = 'darwin'; $env:CGO_ENABLED = '0'; go vet ./internal/engine ./internal/icon ./internal/logx ./internal/nics ./internal/platform ./internal/provider ./internal/state ./internal/tun ./internal/update
Remove-Item Env:GOOS, Env:CGO_ENABLED -ErrorAction SilentlyContinue

Write-Host '==> Upstream sync complete and verified!'
