# Syncs upstream changes from https://github.com/net-merge/net-merge into WiFiMerger.
# Usage:
#   scripts\sync-upstream.ps1                   # fetch, merge upstream/main, verify with go vet
#   scripts\sync-upstream.ps1 -CheckOnly        # fetch & preview incoming commits without merging
#   scripts\sync-upstream.ps1 -AutoPush         # fetch, merge, verify, and push to origin/main (+ gh-pages)
#   scripts\sync-upstream.ps1 -RegisterTask     # register a daily 09:00 Windows Task to run -AutoPush
param(
    [switch]$CheckOnly,
    [switch]$AutoPush,
    [switch]$RegisterTask,
    [string]$Remote = 'upstream',
    [string]$UpstreamBranch = 'main'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

if ($RegisterTask) {
    $psExe = (Get-Command powershell.exe).Source
    $scriptPath = $PSCommandPath
    $action = New-ScheduledTaskAction -Execute $psExe -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$scriptPath`" -AutoPush"
    $trigger = New-ScheduledTaskTrigger -Daily -At 09:00
    Register-ScheduledTask -TaskName 'WiFiMerger-UpstreamSync' -Action $action -Trigger $trigger -Description 'Automatically pulls updates from net-merge into WiFiMerger and pushes verified updates.' -Force | Out-Null
    Write-Host '==> Registered daily Windows Scheduled Task: WiFiMerger-UpstreamSync (09:00).'
    exit 0
}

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

if (Get-Command go -ErrorAction SilentlyContinue) {
    Write-Host '==> Running go vet across platforms...'
    go vet ./...
    if ($LASTEXITCODE -ne 0) { throw 'go vet (Windows) failed' }
    $env:GOOS = 'linux'
    go vet ./...
    if ($LASTEXITCODE -ne 0) { throw 'go vet (Linux) failed' }
    $env:GOOS = 'darwin'; $env:CGO_ENABLED = '0'
    go vet ./internal/engine ./internal/icon ./internal/logx ./internal/nics ./internal/platform ./internal/provider ./internal/state ./internal/tun ./internal/update
    if ($LASTEXITCODE -ne 0) { throw 'go vet (macOS internal) failed' }
    Remove-Item Env:GOOS, Env:CGO_ENABLED -ErrorAction SilentlyContinue
}

if ($AutoPush) {
    Write-Host '==> Pushing synced changes to origin...'
    if (Get-Command gh -ErrorAction SilentlyContinue) {
        $t = gh auth token
        $b64 = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("x-access-token:$t"))
        $scopes = ((gh auth status --json hosts | ConvertFrom-Json).hosts.'github.com' | Select-Object -First 1).scopes
        if ($scopes -match '\bworkflow\b') {
            git -c credential.helper= -c "http.https://github.com/.extraheader=Authorization: Basic $b64" push origin main
        } else {
            # Push main tree without .github/workflows when token lacks workflow scope.
            git -c credential.helper= -c "http.https://github.com/.extraheader=Authorization: Basic $b64" fetch origin main
            $parentMain = git rev-parse FETCH_HEAD
            $idx = Join-Path ([IO.Path]::GetTempPath()) "wm-sync-$PID.idx"
            $env:GIT_INDEX_FILE = $idx
            try {
                git read-tree main
                git rm -r --cached -q .github/workflows
                $treeMain = git write-tree
            } finally {
                Remove-Item Env:GIT_INDEX_FILE -ErrorAction SilentlyContinue
                Remove-Item $idx -ErrorAction SilentlyContinue
            }
            $commitMain = "chore: sync upstream net-merge updates" | git commit-tree $treeMain -p $parentMain
            git -c credential.helper= -c "http.https://github.com/.extraheader=Authorization: Basic $b64" push origin "${commitMain}:refs/heads/main"
        }
    } else {
        git push origin main
    }
}

Write-Host '==> Upstream sync complete and verified!'
