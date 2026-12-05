(() => {
  const RAW_BASE = "https://raw.githubusercontent.com/danishgitt/wifimerger/main";
  const PKG_BASE = "https://danishgitt.github.io/wifimerger/pkg";

  // ---- Theme Switcher ----
  const root = document.documentElement;
  const themeBtn = document.getElementById("theme-toggle");
  const themeLabel = document.getElementById("theme-label");
  const themes = ["system", "light", "dark"];
  let themeIdx = Math.max(0, themes.indexOf(localStorage.getItem("wm-theme") || "system"));

  function applyTheme(mode) {
    if (mode === "system") {
      root.removeAttribute("data-theme");
    } else {
      root.setAttribute("data-theme", mode);
    }
    localStorage.setItem("wm-theme", mode);
    if (themeLabel) {
      themeLabel.textContent = mode === "system" ? "Auto" : mode === "dark" ? "Dark" : "Light";
    }
  }
  applyTheme(themes[themeIdx]);
  themeBtn?.addEventListener("click", () => {
    themeIdx = (themeIdx + 1) % themes.length;
    applyTheme(themes[themeIdx]);
  });

  // ---- Multi-OS CLI Installer Widget ----
  const installSpecs = {
    windows: {
      install: {
        cmd: `irm ${RAW_BASE}/install.ps1 | iex`,
        hint: `Paste into PowerShell and approve the admin prompt. Or build from source: <code>go build -o wifimerger.exe .\\cmd\\wifimerger</code>`,
      },
      uninstall: {
        cmd: `& "$env:ProgramFiles\\WiFiMerger\\wifimerger.exe" quit; Start-Process "$env:ProgramFiles\\WiFiMerger\\unins000.exe" '/SILENT' -Verb RunAs -Wait`,
        hint: `Stops the tray cleanly and runs the silent uninstaller (or use Windows Settings > Apps).`,
      },
    },
    macos: {
      install: {
        cmd: `curl -fsSL ${RAW_BASE}/install.sh | sh`,
        hint: `Uses Homebrew if available, or installs the universal binary and configures <code>sudo wifimerger install</code>.`,
      },
      uninstall: {
        cmd: `curl -fsSL ${RAW_BASE}/install.sh | sh -s -- uninstall`,
        hint: `Stops the tray, removes LaunchAgent autostart, cleans <code>/etc/sudoers.d/wifimerger</code>, and uninstalls.`,
      },
    },
    linux: {
      distros: {
        auto: {
          label: "Auto Script",
          install: `curl -fsSL ${RAW_BASE}/install.sh | sh`,
          uninstall: `curl -fsSL ${RAW_BASE}/install.sh | sh -s -- uninstall`,
          hint: `Detects apt, dnf, zypper, apk, pacman, or Homebrew and sets <code>CAP_NET_ADMIN</code> automatically.`,
        },
        apt: {
          label: "Debian / Ubuntu",
          install: `curl -fsSL ${PKG_BASE}/apt/key.gpg | sudo tee /usr/share/keyrings/wifimerger.gpg >/dev/null && echo "deb [signed-by=/usr/share/keyrings/wifimerger.gpg] ${PKG_BASE}/apt stable main" | sudo tee /etc/apt/sources.list.d/wifimerger.list && sudo apt update && sudo apt install -y wifimerger`,
          uninstall: `wifimerger quit; wifimerger autostart off; sudo apt remove -y wifimerger && sudo rm -f /etc/apt/sources.list.d/wifimerger.list /usr/share/keyrings/wifimerger.gpg`,
          hint: `Signed APT repository for Debian, Ubuntu, Mint, Pop!_OS, and Raspberry Pi OS.`,
        },
        dnf: {
          label: "Fedora / RHEL",
          install: `sudo curl -fsSL -o /etc/yum.repos.d/wifimerger.repo ${PKG_BASE}/rpm/wifimerger.repo && sudo dnf install -y wifimerger`,
          uninstall: `wifimerger quit; wifimerger autostart off; sudo dnf remove -y wifimerger && sudo rm -f /etc/yum.repos.d/wifimerger.repo`,
          hint: `Signed RPM repository for Fedora, RHEL, Rocky Linux, and AlmaLinux.`,
        },
        pacman: {
          label: "Arch / Manjaro",
          install: `printf '\\n[wifimerger]\\nSigLevel = Required\\nServer = ${PKG_BASE}/arch/$arch\\n' | sudo tee -a /etc/pacman.conf && sudo pacman -Sy --noconfirm wifimerger`,
          uninstall: `wifimerger quit; wifimerger autostart off; sudo pacman -R --noconfirm wifimerger && sudo sed -i '/^\\[wifimerger\\]$/,/^Server = .*wifimerger/d' /etc/pacman.conf`,
          hint: `Signed Pacman repository with automatic <code>setcap</code> capability configuration.`,
        },
        apk: {
          label: "Alpine",
          install: `sudo wget -O /etc/apk/keys/wifimerger.rsa.pub ${PKG_BASE}/apk/wifimerger.rsa.pub && echo ${PKG_BASE}/apk | sudo tee -a /etc/apk/repositories && sudo apk add wifimerger`,
          uninstall: `wifimerger quit; wifimerger autostart off; sudo apk del wifimerger && sudo rm -f /etc/apk/keys/wifimerger.rsa.pub`,
          hint: `Lightweight Alpine Linux APK repository.`,
        },
        source: {
          label: "Build Source",
          install: `go build -o wifimerger ./cmd/wifimerger && sudo install -m 755 wifimerger /usr/local/bin/ && sudo setcap cap_net_admin,cap_net_raw+ep /usr/local/bin/wifimerger`,
          uninstall: `wifimerger quit; wifimerger autostart off; sudo rm -f /usr/local/bin/wifimerger`,
          hint: `Requires Go 1.27+ and <code>libcap</code> inside a cloned WiFiMerger repository.`,
        },
      },
    },
    nixos: {
      install: {
        cmd: `sudo nix run github:danishgitt/wifimerger -- run`,
        hint: `Or add <code>inputs.wifimerger.url = "github:danishgitt/wifimerger"</code> and enable <code>programs.wifimerger.enable = true;</code>.`,
      },
      uninstall: {
        cmd: `# Remove programs.wifimerger from configuration.nix, then:\nsudo nixos-rebuild switch`,
        hint: `Declarative NixOS module removes the security wrapper and firewall rule automatically.`,
      },
    },
    android: {
      install: {
        cmd: `# Desktop CLI not needed — install the Android VPN companion APK (Android 8.0+)`,
        hint: `Android uses local <code>VpnService</code> per-connection socket routing (Wi-Fi + mobile data simultaneously).`,
      },
      uninstall: {
        cmd: `adb uninstall org.wifimerger.android`,
        hint: `Or uninstall WiFiMerger directly from Android Settings > Apps.`,
      },
    },
  };

  let currentOS = (() => {
    const ua = navigator.userAgent;
    if (/Macintosh/.test(ua) && navigator.maxTouchPoints <= 1) return "macos";
    if (/Linux|X11|CrOS/.test(ua) && !/Android/.test(ua)) return "linux";
    if (/Android/.test(ua)) return "android";
    return "windows";
  })();
  let currentMode = "install";
  let currentDistro = "auto";

  const osTabs = [...document.querySelectorAll('[data-os]')];
  const modeBtns = [...document.querySelectorAll('[data-mode]')];
  const linuxSub = document.getElementById("linux-subpills");
  const cmdEl = document.getElementById("cmd");
  const hintEl = document.getElementById("hint");
  const copyBtn = document.getElementById("copy");
  const statusSr = document.getElementById("status");

  function renderInstall() {
    if (!cmdEl) return;
    osTabs.forEach((btn) => {
      const sel = btn.dataset.os === currentOS;
      btn.setAttribute("aria-selected", String(sel));
      btn.tabIndex = sel ? 0 : -1;
    });
    modeBtns.forEach((btn) => {
      btn.setAttribute("aria-pressed", String(btn.dataset.mode === currentMode));
    });
    if (linuxSub) {
      linuxSub.hidden = currentOS !== "linux";
      [...linuxSub.querySelectorAll("button")].forEach((b) => {
        b.setAttribute("aria-pressed", String(b.dataset.distro === currentDistro));
      });
    }
    if (currentOS === "linux") {
      const d = installSpecs.linux.distros[currentDistro];
      cmdEl.textContent = d[currentMode];
      hintEl.innerHTML = d.hint;
    } else {
      const spec = installSpecs[currentOS][currentMode];
      cmdEl.textContent = spec.cmd;
      hintEl.innerHTML = spec.hint;
    }
    if (copyBtn) copyBtn.textContent = "Copy";
  }

  osTabs.forEach((btn) => btn.addEventListener("click", () => {
    currentOS = btn.dataset.os;
    renderInstall();
  }));
  modeBtns.forEach((btn) => btn.addEventListener("click", () => {
    currentMode = btn.dataset.mode;
    renderInstall();
  }));
  linuxSub?.querySelectorAll("button").forEach((b) => {
    b.addEventListener("click", () => {
      currentDistro = b.dataset.distro;
      renderInstall();
    });
  });
  copyBtn?.addEventListener("click", async () => {
    const text = cmdEl?.textContent || "";
    try {
      await navigator.clipboard.writeText(text);
    } catch {
      const sel = window.getSelection();
      if (sel && cmdEl) sel.selectAllChildren(cmdEl);
    }
    copyBtn.textContent = "Copied";
    if (statusSr) statusSr.textContent = "Command copied to clipboard";
    setTimeout(() => { copyBtn.textContent = "Copy"; }, 1800);
  });
  renderInstall();

  // ---- Interactive Multi-Link Simulator ----
  const simState = {
    workload: "parallel", // parallel | single | browser | gaming
    autoPause: true,
    gameMode: false,
    coolPhone: false,
    links: {
      wifi: { name: "Wi-Fi", on: true, speed: 120, cap: 0, color: "#2563eb", pathId: "p-wifi" },
      eth: { name: "Ethernet", on: true, speed: 150, cap: 0, color: "#7c3aed", pathId: "p-eth" },
      phone: { name: "iPhone USB", on: true, speed: 65, cap: 0, color: "#ea580c", pathId: "p-phone" },
    },
  };

  const simNodes = {
    heroTotal: document.getElementById("hero-total"),
    heroStatus: document.getElementById("hero-status"),
    heroFlows: document.getElementById("hero-flows"),
    heroGain: document.getElementById("hero-gain"),
    heroBest: document.getElementById("hero-best"),
    barWifi: document.getElementById("bar-wifi"),
    barEth: document.getElementById("bar-eth"),
    barPhone: document.getElementById("bar-phone"),
    lblWifi: document.getElementById("lbl-wifi"),
    lblEth: document.getElementById("lbl-eth"),
    lblPhone: document.getElementById("lbl-phone"),
    simLog: document.getElementById("sim-log"),
    simTotal: document.getElementById("sim-total-label"),
    trainsGroup: document.getElementById("sim-trains"),
  };

  function computeSimulation() {
    const keys = ["wifi", "eth", "phone"];
    const activeLinks = keys.filter((k) => simState.links[k].on);
    const pausedByAuto = simState.autoPause && activeLinks.length < 2;

    const effectiveCap = (k) => {
      const l = simState.links[k];
      if (!l.on) return 0;
      let spd = l.speed;
      if (l.cap > 0) spd = Math.min(spd, l.cap);
      if (k === "phone" && simState.coolPhone) spd = Math.min(spd, 20);
      return spd;
    };

    let flowBudget = 8;
    if (simState.workload === "single") flowBudget = 1;
    else if (simState.workload === "browser") flowBudget = 12;
    else if (simState.workload === "gaming") flowBudget = 9;

    const flows = { wifi: 0, eth: 0, phone: 0 };
    const throughput = { wifi: 0, eth: 0, phone: 0 };

    if (activeLinks.length === 0) {
      return { paused: true, reason: "No adapters online", flows, throughput, total: 0, bestSingle: 0, gainPct: 0 };
    }

    if (pausedByAuto) {
      // Single active adapter carries all flows natively
      const only = activeLinks[0];
      flows[only] = flowBudget;
      throughput[only] = effectiveCap(only);
      return {
        paused: true,
        reason: `Paused: One Connection (${simState.links[only].name} handles traffic directly)`,
        flows,
        throughput,
        total: throughput[only],
        bestSingle: throughput[only],
        gainPct: 0,
      };
    }

    // Scheduler formula: pick adapter with lowest (busy + 1) / weight
    for (let f = 0; f < flowBudget; f++) {
      let candidates = activeLinks.slice();
      if (simState.workload === "gaming" && f === 0 && simState.links.wifi.on) {
        // Flow 0 is the steady UDP game stream pinned on Wi-Fi
        flows.wifi += 1;
        continue;
      }
      if (simState.gameMode && simState.workload === "gaming" && candidates.length > 1) {
        candidates = candidates.filter((k) => k !== "wifi");
      }
      let bestK = candidates[0];
      let bestScore = Infinity;
      for (const k of candidates) {
        const w = Math.max(1, effectiveCap(k));
        const score = (flows[k] + 1) / w;
        if (score < bestScore) {
          bestScore = score;
          bestK = k;
        }
      }
      flows[bestK] += 1;
    }

    for (const k of keys) {
      if (flows[k] > 0) {
        const cap = effectiveCap(k);
        // Single flow uses ~85-100% of link; multiple flows saturate link cleanly
        const utilization = simState.workload === "single" ? 0.96 : Math.min(1, 0.72 + flows[k] * 0.14);
        throughput[k] = Math.round(cap * utilization);
      }
    }

    const total = throughput.wifi + throughput.eth + throughput.phone;
    const bestSingle = Math.max(...activeLinks.map((k) => effectiveCap(k)));
    const gainPct = bestSingle > 0 ? Math.max(0, Math.round(((total - bestSingle) / bestSingle) * 100)) : 0;

    let reason = `Merging ${activeLinks.length} links · Scheduler: min((busy + 1) / weight)`;
    if (simState.workload === "single") {
      reason = "Single TCP flow stays pinned on the fastest link (enable browser parallel downloads to split!)";
    } else if (simState.gameMode && simState.workload === "gaming") {
      reason = "Game Mode active: UDP game stream isolated on Wi-Fi; downloads steered to Ethernet & Phone";
    } else if (simState.coolPhone && simState.links.phone.on) {
      reason = "Cool Down Phone active: iPhone USB throttled to 20 Mbit/s thermal ceiling";
    }

    return { paused: false, reason, flows, throughput, total, bestSingle, gainPct };
  }

  function updateSimulatorUI() {
    const res = computeSimulation();
    const maxRef = 335;

    if (simNodes.heroTotal) simNodes.heroTotal.textContent = `${res.total} Mbps`;
    if (simNodes.heroStatus) {
      simNodes.heroStatus.textContent = res.paused ? "Paused · One Connection" : "Merging Active";
    }
    if (simNodes.heroFlows) {
      simNodes.heroFlows.textContent = `${res.flows.wifi + res.flows.eth + res.flows.phone}`;
    }
    if (simNodes.heroBest) simNodes.heroBest.textContent = `${res.bestSingle} Mbps`;
    if (simNodes.heroGain) simNodes.heroGain.textContent = `+${res.gainPct}%`;

    const setBar = (bar, lbl, key, labelName) => {
      const val = res.throughput[key];
      if (bar) bar.style.width = `${Math.min(100, Math.round((val / maxRef) * 100))}%`;
      if (lbl) lbl.textContent = `${labelName}: ${val} Mbps (${res.flows[key]} flows)`;
    };
    setBar(simNodes.barWifi, simNodes.lblWifi, "wifi", "Wi-Fi");
    setBar(simNodes.barEth, simNodes.lblEth, "eth", "Ethernet");
    setBar(simNodes.barPhone, simNodes.lblPhone, "phone", "iPhone USB");

    if (simNodes.simTotal) simNodes.simTotal.textContent = `Total: ${res.total} Mbps`;
    if (simNodes.simLog) {
      simNodes.simLog.innerHTML = `<span>${res.reason}</span><span>Wi-Fi ${res.flows.wifi} · Eth ${res.flows.eth} · Phone ${res.flows.phone}</span>`;
    }

    // Update SVG line classes & per-card readouts
    for (const k of ["wifi", "eth", "phone"]) {
      const line = document.getElementById(`line-${k}`);
      if (line) line.classList.toggle("off", !simState.links[k].on || res.flows[k] === 0);
      const valEl = document.getElementById(`val-${k}`);
      if (valEl) valEl.textContent = `${simState.links[k].speed} Mbps`;
      const metaEl = document.getElementById(`meta-${k}`);
      if (metaEl) {
        metaEl.textContent = simState.links[k].on
          ? `Relaying ${res.throughput[k]} Mbps · ${res.flows[k]} active flow(s)`
          : "Offline (excluded by health probe)";
      }
      const subEl = document.getElementById(`svg-sub-${k}`);
      if (subEl) {
        subEl.textContent = simState.links[k].on
          ? `${res.throughput[k]} Mbps (${res.flows[k]} flows)`
          : "no internet";
      }
    }

    // Rebuild packet animation circles proportionally
    if (simNodes.trainsGroup) {
      simNodes.trainsGroup.innerHTML = "";
      const ns = "http://www.w3.org/2000/svg";
      for (const k of ["wifi", "eth", "phone"]) {
        const flowCount = res.flows[k];
        if (!simState.links[k].on || flowCount === 0) continue;
        const dots = Math.min(4, Math.max(1, Math.ceil(flowCount / 2)));
        const dur = Math.max(1.2, 4.2 - (res.throughput[k] / 120) * 1.8).toFixed(2);
        for (let i = 0; i < dots; i++) {
          const c = document.createElementNS(ns, "circle");
          c.setAttribute("r", "5.5");
          c.setAttribute("class", "packet-dot");
          c.setAttribute("fill", simState.links[k].color);
          c.setAttribute("stroke", "var(--station)");
          c.setAttribute("stroke-width", "2");
          const anim = document.createElementNS(ns, "animateMotion");
          anim.setAttribute("dur", `${dur}s`);
          anim.setAttribute("repeatCount", "indefinite");
          anim.setAttribute("begin", `${(-(Number(dur) / dots) * i).toFixed(2)}s`);
          const mpath = document.createElementNS(ns, "mpath");
          mpath.setAttribute("href", `#${simState.links[k].pathId}`);
          anim.appendChild(mpath);
          c.appendChild(anim);
          simNodes.trainsGroup.appendChild(c);
        }
      }
    }
  }

  document.querySelectorAll("[data-workload]").forEach((btn) => {
    btn.addEventListener("click", () => {
      simState.workload = btn.dataset.workload;
      document.querySelectorAll("[data-workload]").forEach((b) => b.setAttribute("aria-pressed", String(b === btn)));
      updateSimulatorUI();
    });
  });

  [
    ["toggle-autopause", "autoPause"],
    ["toggle-gamemode", "gameMode"],
    ["toggle-coolphone", "coolPhone"],
  ].forEach(([id, prop]) => {
    const el = document.getElementById(id);
    el?.addEventListener("click", () => {
      simState[prop] = !simState[prop];
      el.setAttribute("aria-pressed", String(simState[prop]));
      updateSimulatorUI();
    });
  });

  ["wifi", "eth", "phone"].forEach((k) => {
    const tog = document.getElementById(`nic-on-${k}`);
    const rng = document.getElementById(`nic-rng-${k}`);
    tog?.addEventListener("change", () => {
      simState.links[k].on = tog.checked;
      updateSimulatorUI();
    });
    rng?.addEventListener("input", () => {
      simState.links[k].speed = Number(rng.value);
      updateSimulatorUI();
    });
  });

  updateSimulatorUI();

  // ---- Interactive Tray Previewer ----
  const trayState = {
    merging: true,
    showISP: true,
    useAllAdapters: true,
    gameMode: false,
    autoPause: true,
    coolPhone: false,
    showSpeed: true,
    wifiCap: 0,
  };

  function renderTray() {
    const wifiSpeed = trayState.wifiCap > 0 ? Math.min(118, trayState.wifiCap) : 118;
    const ethSpeed = 148;
    const phoneSpeed = trayState.coolPhone ? 20 : 60;
    const totalDown = trayState.merging ? wifiSpeed + ethSpeed + phoneSpeed : ethSpeed;
    const totalUp = trayState.merging ? 28 : 11;

    const head = document.getElementById("tray-header");
    const tog = document.getElementById("tray-toggle");
    const pill = document.getElementById("taskbar-speed");
    const rowWifi = document.getElementById("tray-row-wifi");
    const rowEth = document.getElementById("tray-row-eth");
    const rowPhone = document.getElementById("tray-row-phone");

    if (head) head.textContent = `${trayState.merging ? "Merging" : "Paused"}  ·  ↓${totalDown} ↑${totalUp} Mbps`;
    if (tog) tog.textContent = trayState.merging ? "Pause Merging" : "Start Merging";
    if (pill) {
      pill.textContent = trayState.showSpeed
        ? `WiFiMerger (${trayState.merging ? "ON" : "PAUSED"})  ↓${totalDown} ↑${totalUp} Mbps`
        : `WiFiMerger (${trayState.merging ? "ON" : "PAUSED"})`;
    }
    const isp = (name) => (trayState.showISP ? ` · ${name}` : "");
    if (rowWifi) {
      rowWifi.textContent = `Wi-Fi${isp("FiberHome")}  ↓${wifiSpeed} ↑14${trayState.wifiCap > 0 ? `  max ${trayState.wifiCap}` : ""}`;
    }
    if (rowEth) rowEth.textContent = `Ethernet 3${isp("Comcast")}  ↓${ethSpeed} ↑11`;
    if (rowPhone) {
      rowPhone.textContent = `iPhone USB${isp("T-Mobile 5G")}  ↓${phoneSpeed} ↑3.2${trayState.coolPhone && trayState.merging ? "  cooling 20" : ""}`;
    }

    const checks = {
      "tray-isp": trayState.showISP,
      "tray-v6": trayState.useAllAdapters,
      "tray-game": trayState.gameMode,
      "tray-auto": trayState.autoPause,
      "tray-cool": trayState.coolPhone,
      "tray-speed": trayState.showSpeed,
    };
    Object.entries(checks).forEach(([id, val]) => {
      const el = document.querySelector(`#${id} .win-check`);
      if (el) el.textContent = val ? "✓" : "";
    });
  }

  document.getElementById("tray-toggle")?.addEventListener("click", () => { trayState.merging = !trayState.merging; renderTray(); });
  document.getElementById("tray-isp")?.addEventListener("click", () => { trayState.showISP = !trayState.showISP; renderTray(); });
  document.getElementById("tray-v6")?.addEventListener("click", () => { trayState.useAllAdapters = !trayState.useAllAdapters; renderTray(); });
  document.getElementById("tray-game")?.addEventListener("click", () => { trayState.gameMode = !trayState.gameMode; renderTray(); });
  document.getElementById("tray-auto")?.addEventListener("click", () => { trayState.autoPause = !trayState.autoPause; renderTray(); });
  document.getElementById("tray-cool")?.addEventListener("click", () => { trayState.coolPhone = !trayState.coolPhone; renderTray(); });
  document.getElementById("tray-speed")?.addEventListener("click", () => { trayState.showSpeed = !trayState.showSpeed; renderTray(); });
  document.querySelectorAll("[data-cap]").forEach((btn) => {
    btn.addEventListener("click", () => {
      trayState.wifiCap = Number(btn.dataset.cap);
      document.querySelectorAll("[data-cap]").forEach((b) => b.setAttribute("aria-pressed", String(b === btn)));
      renderTray();
    });
  });
  renderTray();

  // ---- Interactive CLI Explorer ----
  const cliExamples = {
    status: `$ wifimerger status
wifimerger is ON (system-wide (tray), pid 18420, up 14m22s)
IPv6: auto: refused, apps fall back to IPv4 so every adapter is used (not every adapter has IPv6)
Wi-Fi          v4 up          v6 -           link down  118.4 up  14.2 Mbit/s  via wifimerger  114.0  active  12  total   184  w 1.00/1.00  failed 0
Ethernet 3     v4 up          v6 up          link down  148.9 up  11.0 Mbit/s  via wifimerger  145.6  active  16  total   241  w 1.26/1.00  failed 0
iPhone USB     v4 up          v6 up          link down   59.1 up   3.4 Mbit/s  via wifimerger   58.2  active   7  total    92  w 0.52/1.00  failed 0  phone`,
    list: `$ wifimerger list
USE   Home Fiber (Wi-Fi)  v4 192.168.1.42  (index 14)
USE   Ethernet 3  v4 10.0.4.18  v6 2001:db8:1::18  (index 9)
USE   iPhone USB  v4 172.20.10.2  v6 2607:fb90::2  (phone hotspot)  (index 21)
skip  Tailscale: looks like a virtual/VPN adapter (name)
skip  vEthernet (Default Switch): virtual/VPN adapter (Hyper-V Virtual Ethernet Adapter)`,
    limit: `$ wifimerger limit "iPhone USB" 20
iPhone USB: 20 Mbit/s.

$ wifimerger limit
iPhone USB     20 Mbit/s`,
    socks: `$ wifimerger socks -listen 127.0.0.1:1080
  + Wi-Fi  v4 192.168.1.42
  + Ethernet 3  v4 10.0.4.18  v6 2001:db8:1::18
wifimerger SOCKS5 listening on 127.0.0.1:1080`,
    waybar: `$ wifimerger status -waybar
{"text":"↓326 ↑28","tooltip":"wifimerger is on (Mbps)\\nWi-Fi  ↓118 ↑14\\nEthernet 3  ↓149 ↑11\\niPhone USB  ↓59 ↑3.4","class":"on"}`,
    alias: `$ wifimerger alias "Ethernet 3" "Office Fiber"
Ethernet 3: display name is Office Fiber.`,
  };

  const cliOut = document.getElementById("cli-output");
  const cliBtns = [...document.querySelectorAll("[data-cli]")];
  cliBtns.forEach((btn) => {
    btn.addEventListener("click", () => {
      cliBtns.forEach((b) => b.setAttribute("aria-selected", String(b === btn)));
      if (cliOut) cliOut.textContent = cliExamples[btn.dataset.cli] || "";
    });
  });
})();
