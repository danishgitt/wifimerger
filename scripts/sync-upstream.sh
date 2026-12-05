#!/usr/bin/env bash
# Syncs upstream changes from https://github.com/net-merge/net-merge into WiFiMerger.
# Usage:
#   scripts/sync-upstream.sh              # fetch, merge upstream/main, verify
#   scripts/sync-upstream.sh --check      # fetch & preview incoming commits only
#   scripts/sync-upstream.sh --push       # fetch, merge, verify, and push to origin/main
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

REMOTE=${REMOTE:-upstream}
BRANCH=${UPSTREAM_BRANCH:-main}
CHECK_ONLY=0
AUTO_PUSH=0
for arg in "$@"; do
    case "$arg" in
        --check) CHECK_ONLY=1 ;;
        --push)  AUTO_PUSH=1 ;;
    esac
done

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

if [ "$AUTO_PUSH" -eq 1 ]; then
    echo "==> Pushing synced changes to origin/main..."
    git push origin main
fi

echo "==> Upstream sync complete and verified!"
