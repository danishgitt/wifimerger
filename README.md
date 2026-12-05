<p align="center">
  <img src="docs/icon.png" width="128" alt="WiFiMerger icon">
</p>

<h1 align="center">WiFiMerger</h1>

<p align="center">
  <strong>Use all your internet connections at the same time.</strong><br>
  Combine Wi-Fi, Ethernet, and phone hotspots locally so downloads, games, and browsers get the speed of every active connection added up.
</p>

<p align="center">
  <a href="https://danishgitt.github.io/wifimerger/">Interactive Website</a> ·
  <a href="https://github.com/danishgitt/wifimerger/releases/latest">Download</a> ·
  <a href="#install">Install Guides</a> ·
  <a href="#add-a-second-connection">Add a Second Connection</a> ·
  <a href="#cli-commands">CLI Reference</a> ·
  <a href="docs/DEVELOPING.md">How It Works</a> ·
  <a href="docs/UPSTREAM_SYNC.md">Upstream Sync</a>
</p>

<p align="center">
  <a href="https://github.com/danishgitt/wifimerger/actions/workflows/ci.yml"><img src="https://github.com/danishgitt/wifimerger/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/danishgitt/wifimerger/releases"><img src="https://img.shields.io/github/v/release/danishgitt/wifimerger" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-10b981" alt="MIT license"></a>
  <img src="https://img.shields.io/badge/platforms-Windows%20%7C%20macOS%20%7C%20Linux%20%7C%20NixOS-0ea5e9" alt="Windows, macOS, Linux and NixOS">
  <img src="https://img.shields.io/badge/upstream-net--merge-6366f1" alt="Tracks net-merge upstream">
</p>

---

## About WiFiMerger

**WiFiMerger** (`wifimerger`) is a free, open-source multi-link connection merger for **Windows, macOS, Linux, and NixOS**.
It creates a local virtual adapter (`wifimerger`) and routes every new TCP/UDP connection across your active internet interfaces (Wi-Fi, Ethernet, USB tethering, mobile hotspots) using a userland TCP/IP stack (`gVisor` + `tun2socks`) and adaptive weighted scheduling.

- **No account, no remote server, no VPN:** Your traffic goes straight out of your own connections.
- **Smart scheduling:** Faster links automatically receive more connections via `min((busy_flows + 1) / weight)`. Dead or captive-portal links receive zero traffic until they recover.
- **Phone hotspot protection:** Automatically recognizes iPhone hotspots (`172.20.10.0/28` / USB) to minimize mobile radio wakeups, plus optional **Cool Down Phone** thermal throttling.
- **Game Mode:** Detects active gaming/voice UDP streams and keeps new bulk downloads off that adapter.
- **Crash-safe & isolated:** Uses its own Wintun GUID, mutex (`Global\wifimerger`), Linux socket (`@wifimerger`), and state directories—if WiFiMerger stops or crashes, the virtual adapter and `/1` routes disappear cleanly.

---

## Where It Helps (and Where It Doesn't)

| Workload | Result | Why |
|---|---|---|
| Steam / game launchers, torrents, IDM / `aria2c` | **Combined speed** | Opens multiple parallel connections across all links |
| Browsers loading modern web pages & cloud uploads | **Faster overall** | Parallel requests spread across Wi-Fi, Ethernet & tether |
| Single-connection file download | **Uses fastest link** | One TCP stream cannot be split without a remote server |

> **Tip for faster browser downloads:** Enable **Parallel downloading** in Chromium browsers (`chrome://flags/#enable-parallel-downloading`, `edge://flags/#enable-parallel-downloading`, `brave://flags/#enable-parallel-downloading`), or use `aria2c -x 8 -s 8 <url>`.

---

## Install

### Windows (PowerShell)

**One-line installer** (downloads the latest setup or falls back to building from a local source checkout):

```powershell
irm https://raw.githubusercontent.com/danishgitt/wifimerger/main/install.ps1 | iex
```

**Build from source (Windows):**

```powershell
git clone https://github.com/danishgitt/wifimerger.git
cd wifimerger
go build -trimpath -ldflags "-s -w" -o wifimerger.exe .\cmd\wifimerger
go build -trimpath -ldflags "-s -w -H=windowsgui -X main.defaultCmd=tray" -o wifimerger-tray.exe .\cmd\wifimerger
.\scripts\fetch-wintun.ps1 -OutDir .
.\wifimerger-tray.exe
```

### macOS & Linux

**One-line installer** (detects Homebrew, `apt`, `dnf`, `yum`, `zypper`, `apk`, `pacman`, tarball, or local source):

```sh
curl -fsSL https://raw.githubusercontent.com/danishgitt/wifimerger/main/install.sh | sh
```

**Build and install directly from this cloned repository:**

```sh
git clone https://github.com/danishgitt/wifimerger.git
cd wifimerger
WIFIMERGER_METHOD=source ./install.sh
```

<details>
<summary><strong>Manual OS-by-OS Installation Commands</strong></summary>
<br>

**macOS (Homebrew):**
```sh
brew install danishgitt/tap/wifimerger && sudo "$(brew --prefix)/bin/wifimerger" install && wifimerger tray
```

**macOS (from source, requires Xcode Command Line Tools + Go):**
```sh
go build -o wifimerger ./cmd/wifimerger && sudo ./wifimerger install && wifimerger tray
```

**Debian / Ubuntu / Linux Mint / Pop!_OS / Raspberry Pi OS (`apt`):**
```sh
curl -fsSL https://danishgitt.github.io/wifimerger/pkg/apt/key.gpg | sudo tee /usr/share/keyrings/wifimerger.gpg >/dev/null
echo "deb [signed-by=/usr/share/keyrings/wifimerger.gpg] https://danishgitt.github.io/wifimerger/pkg/apt stable main" | sudo tee /etc/apt/sources.list.d/wifimerger.list
sudo apt update && sudo apt install -y wifimerger
```

**Fedora / RHEL / Rocky / Alma (`dnf`):**
```sh
sudo curl -fsSL -o /etc/yum.repos.d/wifimerger.repo https://danishgitt.github.io/wifimerger/pkg/rpm/wifimerger.repo && sudo dnf install -y wifimerger
```

**openSUSE (`zypper`):**
```sh
sudo zypper addrepo https://danishgitt.github.io/wifimerger/pkg/rpm/wifimerger.repo && sudo zypper --gpg-auto-import-keys install -y wifimerger
```

**Arch / Manjaro / EndeavourOS (`pacman`):**
```sh
printf '\n[wifimerger]\nSigLevel = Required\nServer = https://danishgitt.github.io/wifimerger/pkg/arch/$arch\n' | sudo tee -a /etc/pacman.conf
sudo pacman -Sy --noconfirm wifimerger
```

**Alpine (`apk`):**
```sh
sudo wget -O /etc/apk/keys/wifimerger.rsa.pub https://danishgitt.github.io/wifimerger/pkg/apk/wifimerger.rsa.pub
echo https://danishgitt.github.io/wifimerger/pkg/apk | sudo tee -a /etc/apk/repositories && sudo apk add wifimerger
```

**Any Linux (from source with `CAP_NET_ADMIN`):**
```sh
go build -o wifimerger ./cmd/wifimerger
sudo install -m 755 wifimerger /usr/local/bin/
sudo setcap cap_net_admin,cap_net_raw+ep /usr/local/bin/wifimerger
wifimerger tray
```

**NixOS (Flake):**
```nix
# flake.nix
inputs.wifimerger.url = "github:danishgitt/wifimerger";

# configuration.nix
imports = [ inputs.wifimerger.nixosModules.default ];
programs.wifimerger = {
  enable = true;
  autostart = true;
};
```
Try without installing: `sudo nix run github:danishgitt/wifimerger -- run`

</details>

---

## Uninstall

**Windows (PowerShell):**
```powershell
& "$env:ProgramFiles\WiFiMerger\wifimerger.exe" quit; Start-Process "$env:ProgramFiles\WiFiMerger\unins000.exe" '/SILENT' -Verb RunAs -Wait
```

**macOS and Linux:**
```sh
curl -fsSL https://raw.githubusercontent.com/danishgitt/wifimerger/main/install.sh | sh -s -- uninstall
```

---

## Add a Second Connection

WiFiMerger needs **two or more** independent internet links (e.g., home Wi-Fi + mobile hotspot/USB tether, or two distinct ISP uplinks).

- **Windows & Linux:** Plug in your phone and enable *USB tethering* (Android) or *Personal Hotspot* (iPhone).
- **macOS + iPhone:** Plug in via USB, tap *Trust*, and turn on *Settings > Personal Hotspot > Allow Others to Join*.
- **macOS + Android:** Install **TetherKit**, turn on *USB tethering*, start WiFiMerger first, then click **Apply** in TetherKit.

---

## CLI Commands

```
wifimerger tray                      System tray icon (normal desktop mode)
wifimerger run                       System-wide mode in a console window
wifimerger on | off                  Start / pause merging in the running tray
wifimerger quit                      Pause merging and exit the tray
wifimerger status                    Live throughput, link health, and weights (-waybar for JSON)
wifimerger list                      Show detected adapters and why others were skipped
wifimerger limit <adapter> <Mbit/s>  Cap an adapter (0 or unlimited removes the cap)
wifimerger alias <adapter> [name]    Set or remove a friendly display name
wifimerger isp-names on|off          Toggle ISP name lookup in the tray
wifimerger autostart on|off|status   Start at sign-in without a UAC/password prompt
wifimerger socks                     Local SOCKS5 proxy on 127.0.0.1:1080 (no admin needed)
wifimerger cleanup                   Clean up leftover routes after an unexpected crash
wifimerger install                   macOS: configure passwordless sudo helper for tray
wifimerger version                   Print version
```

---

## Interactive Website

The `website/` folder contains WiFiMerger's multi-page interactive site ([live preview](https://danishgitt.github.io/wifimerger/)), featuring:
- **Multi-OS CLI Installer Switcher** (Windows, macOS, Linux distros, NixOS, Android + Install/Uninstall toggle)
- **Live Multi-Link Packet & Speed Simulator** (`min((busy + 1) / weight)` scheduler visualization)
- **Interactive Tray Menu & Speed Badge Previewer**
- **Interactive CLI Command Explorer** & **Light/Dark Theme Toggle**

Preview locally anytime:
```powershell
.\website\serve.ps1
```

---

## Syncing Upstream Updates (`net-merge`)

WiFiMerger keeps `https://github.com/net-merge/net-merge` configured as the `upstream` remote. Pull upstream improvements anytime:

- **Windows:** `.\scripts\sync-upstream.ps1` (`-CheckOnly` to preview)
- **macOS / Linux:** `./scripts/sync-upstream.sh` (`--check` to preview)
- **GitHub Actions:** [.github/workflows/sync-upstream.yml](.github/workflows/sync-upstream.yml)

See [docs/UPSTREAM_SYNC.md](docs/UPSTREAM_SYNC.md) and [docs/DEVELOPING.md](docs/DEVELOPING.md).

---

## Troubleshooting

- **Second link doesn't increase speed:** Wi-Fi and Ethernet connected to the **same router** share one upstream ISP line. Also verify multi-connection apps are used (single TCP streams use one link).
- **VPN app is active:** Device-level VPNs capture all traffic before WiFiMerger. Run the VPN on your router instead.
- **Windows switches off Wi-Fi when Ethernet connects:** Open `gpedit.msc` → *Computer Configuration → Administrative Templates → Network → Windows Connection Manager* → set **Minimize the number of simultaneous connections to the Internet or a Windows domain** to **Disabled**.
- **Waybar integration (Sway/Hyprland):**
  ```jsonc
  "custom/wifimerger": {
      "exec": "wifimerger status -waybar",
      "return-type": "json",
      "interval": 2,
      "on-click": "wifimerger on",
      "on-click-right": "wifimerger off"
  }
  ```

---

## Privacy & License

WiFiMerger has **zero accounts, analytics, or telemetry**. Outbound utility probes only contact `1.1.1.1` / `8.8.8.8` (port 443 TCP reachability), `api.github.com` (toggleable update check), and `ipwho.is` / `ipinfo.io` (toggleable ISP labels).

Licensed under the [MIT License](LICENSE). Based on [net-merge](https://github.com/net-merge/net-merge) (Copyright (c) 2026 Rohit Mahto). See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
