#!/bin/sh
# Installs WiFiMerger on macOS or Linux, the easiest way the machine allows:
#
#   curl -fsSL https://raw.githubusercontent.com/danishgitt/wifimerger/main/install.sh | sh
#
# Linux: the system's package manager (apt, dnf, yum, zypper, apk, pacman) from WiFiMerger's signed
# repositories, so it updates with everything else; otherwise Homebrew; otherwise the release tarball,
# or local Go source build if run inside a cloned repository.
# macOS: Homebrew if it is installed, otherwise the release tarball.
# Then it starts the tray. WIFIMERGER_METHOD=tarball|source skips package managers,
# WIFIMERGER_NO_START=1 leaves the tray off. Running it again updates an installed WiFiMerger.
#
# Uninstall, however it was installed:
#
#   curl -fsSL https://raw.githubusercontent.com/danishgitt/wifimerger/main/install.sh | sh -s -- uninstall
set -eu

REPO=${WIFIMERGER_REPO:-https://github.com/danishgitt/wifimerger}
BASE=${WIFIMERGER_PKG_BASE:-https://danishgitt.github.io/wifimerger/pkg}
TAP=${WIFIMERGER_TAP:-danishgitt/tap/wifimerger}
FPR=${WIFIMERGER_GPG_FPR:-}

say() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
die() { printf 'wifimerger install: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
fetch() {
    if have curl; then curl -fsSL "$1"; elif have wget; then wget -qO- "$1"; else die "needs curl or wget"; fi
}

if [ "$(id -u)" = 0 ]; then SUDO=
elif have sudo; then SUDO=sudo
elif have doas; then SUDO=doas
else die "run it as root, or install sudo"; fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

install_binary() {
    bin_path=$1
    if [ "$(uname -s)" = Darwin ]; then
        $SUDO "$bin_path" install
    else
        $SUDO install -D -m 755 "$bin_path" /usr/local/bin/wifimerger
        if have setcap; then
            $SUDO setcap cap_net_admin,cap_net_raw+ep /usr/local/bin/wifimerger
        else
            say "setcap not found: install libcap, then run: sudo setcap cap_net_admin,cap_net_raw+ep /usr/local/bin/wifimerger"
        fi
    fi
}

source_build() {
    have go || die "Go is required to build from source"
    [ -f "./cmd/wifimerger/main.go" ] || die "run from the repository root for source build"
    say "Building WiFiMerger from local source"
    go build -trimpath -ldflags "-s -w" -o "$tmp/wifimerger" ./cmd/wifimerger
    install_binary "$tmp/wifimerger"
}

tarball() {
    if [ "$(uname -s)" = Darwin ]; then
        name=macos-universal
    else
        case $(uname -m) in
            i?86) name=linux-i686 ;;
            armv8l) name=linux-armv7l ;;
            *) name=linux-$(uname -m) ;;
        esac
    fi
    say "Downloading WiFiMerger ($name)"
    if fetch "$REPO/releases/latest/download/wifimerger-$name.tar.gz" | tar -xz -C "$tmp" wifimerger; then
        install_binary "$tmp/wifimerger"
    elif [ -f "./cmd/wifimerger/main.go" ] && have go; then
        say "Release tarball unavailable; falling back to local Go source build"
        source_build
    elif have go && have git; then
        say "Release tarball unavailable; cloning $REPO to build from source"
        git clone --depth 1 "$REPO.git" "$tmp/src" >/dev/null 2>&1
        (cd "$tmp/src" && go build -trimpath -ldflags "-s -w" -o "$tmp/wifimerger" ./cmd/wifimerger)
        install_binary "$tmp/wifimerger"
    else
        die "no download for $name; see $REPO/releases"
    fi
}

homebrew() {
    say "Installing with Homebrew"
    if brew list --formula wifimerger >/dev/null 2>&1; then
        brew update --quiet
        brew upgrade "$TAP"
    else
        brew install "$TAP"
    fi
    bin=$(brew --prefix)/bin/wifimerger
    if [ "$(uname -s)" = Darwin ]; then
        $SUDO "$bin" install
    else
        $SUDO setcap cap_net_admin,cap_net_raw+ep "$(readlink -f "$bin")"
    fi
}

apt_install() {
    say "Installing with apt"
    fetch "$BASE/apt/key.gpg" > "$tmp/key.gpg"
    $SUDO install -D -m 644 "$tmp/key.gpg" /usr/share/keyrings/wifimerger.gpg
    echo "deb [signed-by=/usr/share/keyrings/wifimerger.gpg] $BASE/apt stable main" | $SUDO tee /etc/apt/sources.list.d/wifimerger.list >/dev/null
    $SUDO apt-get update -qq
    $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq wifimerger
}

rpm_install() {
    say "Installing with $1"
    fetch "$BASE/rpm/wifimerger.repo" > "$tmp/wifimerger.repo"
    $SUDO install -m 644 "$tmp/wifimerger.repo" /etc/yum.repos.d/wifimerger.repo
    $SUDO "$1" clean expire-cache >/dev/null
    $SUDO "$1" install -y wifimerger
    $SUDO "$1" upgrade -y wifimerger
}

zypper_install() {
    say "Installing with zypper"
    $SUDO zypper --non-interactive lr wifimerger >/dev/null 2>&1 || $SUDO zypper --non-interactive addrepo "$BASE/rpm/wifimerger.repo"
    $SUDO zypper --non-interactive --gpg-auto-import-keys refresh wifimerger
    $SUDO zypper --non-interactive install wifimerger
}

apk_install() {
    say "Installing with apk"
    fetch "$BASE/apk/wifimerger.rsa.pub" > "$tmp/wifimerger.rsa.pub"
    $SUDO install -m 644 "$tmp/wifimerger.rsa.pub" /etc/apk/keys/wifimerger.rsa.pub
    grep -qx "$BASE/apk" /etc/apk/repositories || echo "$BASE/apk" | $SUDO tee -a /etc/apk/repositories >/dev/null
    $SUDO apk add --update-cache --upgrade wifimerger
}

pacman_install() {
    say "Installing with pacman"
    $SUDO pacman-key --list-secret-keys 2>/dev/null | grep -q '^sec' || $SUDO pacman-key --init
    if [ -n "$FPR" ] && ! $SUDO pacman-key --list-keys "$FPR" >/dev/null 2>&1; then
        fetch "$BASE/apt/key.asc" > "$tmp/key.asc"
        $SUDO pacman-key --add "$tmp/key.asc"
        $SUDO pacman-key --lsign-key "$FPR"
    fi
    grep -q '^\[wifimerger\]' /etc/pacman.conf ||
        printf '\n[wifimerger]\nSigLevel = Required\nServer = %s/arch/$arch\n' "$BASE" | $SUDO tee -a /etc/pacman.conf >/dev/null
    $SUDO pacman -Sy --needed --noconfirm wifimerger
}

uninstall() {
    say "Stopping WiFiMerger"
    if have wifimerger; then
        wifimerger quit >/dev/null 2>&1 || true
        $SUDO wifimerger off >/dev/null 2>&1 || true
        wifimerger autostart off >/dev/null 2>&1 || true
        sleep 2
    fi
    if [ "$(uname -s)" = Darwin ]; then
        for exe in /opt/wifimerger/bin/wifimerger /usr/local/bin/wifimerger; do
            [ -x "$exe" ] && { $SUDO "$exe" uninstall || true; break; }
        done
        if have brew && brew list --formula wifimerger >/dev/null 2>&1; then
            say "Removing with Homebrew"
            brew uninstall wifimerger
            brew untap danishgitt/tap >/dev/null 2>&1 || true
        fi
        $SUDO rm -rf /var/run/wifimerger "/Library/Application Support/wifimerger" "$HOME/Library/Logs/wifimerger.log"
    else
        if have dpkg && dpkg -s wifimerger >/dev/null 2>&1; then
            say "Removing with apt"
            $SUDO env DEBIAN_FRONTEND=noninteractive apt-get remove -y -qq wifimerger
            $SUDO rm -f /etc/apt/sources.list.d/wifimerger.list /usr/share/keyrings/wifimerger.gpg
        elif have rpm && rpm -q wifimerger >/dev/null 2>&1; then
            if have zypper; then
                say "Removing with zypper"
                $SUDO zypper --non-interactive remove wifimerger
                $SUDO zypper --non-interactive removerepo wifimerger >/dev/null 2>&1 || true
            else
                pm=dnf; have dnf || pm=yum
                say "Removing with $pm"
                $SUDO "$pm" remove -y wifimerger
                $SUDO rm -f /etc/yum.repos.d/wifimerger.repo
            fi
        elif have apk && apk info -e wifimerger >/dev/null 2>&1; then
            say "Removing with apk"
            $SUDO apk del wifimerger
            $SUDO sed -i "\#^$BASE/apk\$#d" /etc/apk/repositories
            $SUDO rm -f /etc/apk/keys/wifimerger.rsa.pub
        elif have pacman && pacman -Q wifimerger >/dev/null 2>&1; then
            say "Removing with pacman"
            $SUDO pacman -R --noconfirm wifimerger
            $SUDO sed -i '/^\[wifimerger\]$/,/^Server = .*wifimerger/d' /etc/pacman.conf
            [ -n "$FPR" ] && $SUDO pacman-key --delete "$FPR" >/dev/null 2>&1 || true
        fi
        if have brew && brew list --formula wifimerger >/dev/null 2>&1; then
            say "Removing with Homebrew"
            brew uninstall wifimerger
            brew untap danishgitt/tap >/dev/null 2>&1 || true
        fi
        $SUDO rm -f /usr/local/bin/wifimerger
        rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/wifimerger"
    fi
    hash -r 2>/dev/null || true
    have wifimerger && die "a wifimerger binary is still at $(command -v wifimerger); remove it by hand"
    say "WiFiMerger is uninstalled. Your network settings are back to normal."
}

case ${1:-} in
    uninstall|--uninstall) uninstall; exit 0 ;;
    '') ;;
    *) die "unknown option $1 (use: uninstall)" ;;
esac

method=${WIFIMERGER_METHOD:-auto}
if [ "$method" = source ]; then
    source_build
elif [ "$(uname -s)" = Darwin ]; then
    pgrep -qf 'wifimerger tray' && { wifimerger quit 2>/dev/null || true; sleep 2; }
    $SUDO mkdir -p /usr/local/bin
    if [ "$method" = auto ] && have brew && [ "$(id -u)" != 0 ]; then homebrew; else tarball; fi
elif [ "$(uname -s)" = Linux ]; then
    if [ -f /etc/NIXOS ]; then
        die "on NixOS use the flake module instead: $REPO#nixos"
    elif [ "$method" != auto ]; then tarball
    elif [ -n "$FPR" ] && have apt-get && have dpkg && case $(dpkg --print-architecture) in amd64|arm64|armhf|i386|loong64|ppc64el|riscv64|s390x) true ;; *) false ;; esac; then apt_install || tarball
    elif have dnf && [ -n "$FPR" ]; then rpm_install dnf || tarball
    elif have yum && [ -n "$FPR" ]; then rpm_install yum || tarball
    elif have zypper && [ -n "$FPR" ]; then zypper_install || tarball
    elif have apk && [ -n "$FPR" ]; then apk_install || tarball
    elif have pacman && [ -n "$FPR" ]; then pacman_install || tarball
    elif have brew && [ "$(id -u)" != 0 ]; then homebrew || tarball
    else tarball; fi
else
    die "this script is for macOS and Linux; on Windows run in PowerShell: irm https://raw.githubusercontent.com/danishgitt/wifimerger/main/install.ps1 | iex"
fi

have wifimerger || PATH=$PATH:/usr/local/bin
say "Installed $(wifimerger version)"

running=
have pgrep && pgrep -f 'wifimerger tray' >/dev/null && running=1
if [ "${WIFIMERGER_NO_START:-}" = 1 ]; then
    say "Start it with: wifimerger tray${running:+ (quit the running one first)}"
elif [ "$(uname -s)" = Darwin ] || { [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && [ "$(id -u)" != 0 ]; }; then
    [ -n "$running" ] && { wifimerger quit >/dev/null 2>&1 || true; sleep 2; }
    nohup wifimerger tray >/dev/null 2>&1 &
    say "Started: look for the WiFiMerger icon in the menu bar or tray. To start it at sign-in: wifimerger autostart on"
else
    say "Start it with: wifimerger tray (from your desktop session), or wifimerger run (any terminal, as root)"
    [ -n "$running" ] && say "The running WiFiMerger is still the old version: quit it and start it again"
fi
