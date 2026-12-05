#!/usr/bin/env bash
# Syncs upstream changes from https://github.com/net-merge/net-merge into the local WiFiMerger branch.
# Usage:
#   scripts/sync-upstream.sh              # fetch & merge upstream/main
#   scripts/sync-upstream.sh --check      # fetch & show incoming commits only
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

REMOTE=${REMOTE:-upstream}
BRANCH=${UPSTREAM_BRANCH:-main}
CHECK_ONLY=0
if [ "${1:-}" = "--check" ]; then CHECK_ONLY=1; fi

if ! git remote get-url "$REMOTE" >/dev/null 2>&1; then
    echo "==> Adding remote $REMOTE -> https://github.com/net-merge/net-merge.git"
    git remote add "$REMOTE" https://github.com/net-merge/net-merge.git
fi

echo "==> Fetching $REMOTE/$BRANCH..."
git fetch "$REMOTE" "$BRANCH"

AHEAD=$(git log --oneline "HEAD..$REMOTE/$BRANCH")
if [ -z "$AHEAD" ]; then
    echo "==> Already up to date with upstream."
    exit 0
fi

echo "==> New upstream commits available:"
printf '%s\n' "$AHEAD"

if [ "$CHECK_ONLY" -eq 1 ]; then
    echo "==> --check mode: no merge performed."
    exit 0
fi

if [ -n "$(git status --porcelain)" ]; then
    echo "Working tree has uncommitted changes. Commit or stash them first." >&2
    exit 1
fi

echo "==> Merging $REMOTE/$BRANCH..."
if ! git merge --no-edit "$REMOTE/$BRANCH"; then
    echo "Merge conflicts detected. Keep WiFiMerger identity & MIT notice in LICENSE, then commit." >&2
    exit 1
fi

echo "==> Running go vet and go test..."
go vet ./...
GOOS=linux go vet ./...
GOOS=darwin CGO_ENABLED=0 go vet ./internal/engine ./internal/icon ./internal/logx ./internal/nics ./internal/platform ./internal/provider ./internal/state ./internal/tun ./internal/update
go test ./...
echo "==> Upstream sync complete and verified!"
