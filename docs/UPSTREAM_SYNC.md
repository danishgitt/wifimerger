# Syncing Upstream Updates (`net-merge` -> `WiFiMerger`)

This repository tracks [`https://github.com/net-merge/net-merge`](https://github.com/net-merge/net-merge) on the `upstream` git remote so you can pull upstream bugfixes, performance improvements, and platform updates at any time while keeping WiFiMerger's brand identity, MIT attribution, isolated runtime identifiers, and interactive website intact.

## Remote Layout

| Remote | Purpose | URL |
|---|---|---|
| `upstream` | Official `net-merge` source repository | `https://github.com/net-merge/net-merge.git` |
| `origin` (optional) | Your own WiFiMerger fork on GitHub | `https://github.com/<your-user>/wifimerger.git` |

## One-Command Sync

### Windows (PowerShell)
```powershell
# Preview incoming upstream commits without changing files:
.\scripts\sync-upstream.ps1 -CheckOnly

# Fetch, merge upstream/main, and run cross-platform go vet checks:
.\scripts\sync-upstream.ps1
```

### macOS / Linux (Bash)
```sh
# Preview incoming upstream commits:
./scripts/sync-upstream.sh --check

# Fetch, merge upstream/main, and run go vet + go test:
./scripts/sync-upstream.sh
```

## Automated GitHub Actions Sync

If you push this repository to your own GitHub repo, `.github/workflows/sync-upstream.yml` checks `upstream/main` every Monday at 06:00 UTC (or manually via **Actions > sync-upstream > Run workflow**) and opens a pull request whenever upstream publishes new commits.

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
