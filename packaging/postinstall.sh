#!/bin/sh
# Lets wifimerger create its virtual adapter without running as root. File capabilities are
# dropped whenever the binary is replaced, so this runs on every install and upgrade.
if command -v setcap >/dev/null 2>&1; then
    setcap cap_net_admin,cap_net_raw+ep /usr/bin/wifimerger || echo "wifimerger: setcap failed; run: sudo setcap cap_net_admin,cap_net_raw+ep /usr/bin/wifimerger"
else
    echo "wifimerger: setcap not found; install libcap and run: sudo setcap cap_net_admin,cap_net_raw+ep /usr/bin/wifimerger"
fi
exit 0
