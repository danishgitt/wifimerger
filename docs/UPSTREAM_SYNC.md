# Syncing Upstream Updates (`net-merge` -> `WiFiMerger`)

This repository tracks [`https://github.com/net-merge/net-merge`](https://github.com/net-merge/net-merge) on the `upstream` git remote so you can pull upstream bugfixes, performance improvements, and platform updates automatically while keeping WiFiMerger's brand identity, MIT attribution, isolated runtime identifiers, and interactive website intact.

## Remote Layout

| Remote | Purpose | URL |
|---|---|---|
| `upstream` | Official `net-merge` source repository | `https://github.com/net-merge/net-merge.git` |
| `origin` | Your WiFiMerger repository on GitHub | `https://github.com/danishgitt/wifimerger.git` |

## One-Command & Automatic Sync

### Windows (PowerShell)
```powershell
# Preview incoming upstream commits without changing files:
.\scripts\sync-upstream.ps1 -CheckOnly

# Fetch, merge upstream/main, and run cross-platform go vet checks:
.\scripts\sync-upstream.ps1

# Fetch, merge, verify, and automatically push updates to origin/main:
.\scripts\sync-upstream.ps1 -AutoPush

# Register a daily 09:00 Windows Scheduled Task (WiFiMerger-UpstreamSync) for automatic sync:
.\scripts\sync-upstream.ps1 -RegisterTask
```

### macOS / Linux (Bash)
```sh
# Preview incoming upstream commits:
./scripts/sync-upstream.sh --check

# Fetch, merge upstream/main, run go vet + go test, and push to origin/main:
./scripts/sync-upstream.sh --push
```

## Automated GitHub Actions Sync

When `.github/workflows/` is enabled on GitHub, [.github/workflows/sync-upstream.yml](../.github/workflows/sync-upstream.yml) checks `upstream/main` every Monday at 06:00 UTC (or manually via **Actions > sync-upstream > Run workflow**) and opens a pull request whenever upstream publishes new commits.

## Conflict & Identity Rules When Merging

1. **Preserve `LICENSE` and `THIRD-PARTY-NOTICES.md`**: Keep both the original MIT notice (`Copyright (c) 2026 Rohit Mahto`) and `Copyright (c) 2026 WiFiMerger Contributors`.
2. **Keep runtime isolation IDs**: Never revert the Wintun GUID, Inno Setup `AppId`, `tunName = "wifimerger"`, `Global\wifimerger`, `@wifimerger`, `/var/run/wifimerger*`, or `org.wifimerger.wifimerger`.
3. **Keep `go.mod` module path**: Module name stays `wifimerger`.
4. **Verify after every merge**:
   ```sh
   go vet ./...
   GOOS=linux go vet ./...
   go test ./...
   ```
