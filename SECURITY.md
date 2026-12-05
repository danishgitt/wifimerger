# Security

## Reporting a problem

Please **do not open a public issue** for a security problem.

Report it privately instead using **Report a vulnerability** on the repository's
[Security tab](https://github.com/danishgitt/wifimerger/security/advisories/new).

Please include what you found, the steps to reproduce it, and your OS and `wifimerger version`.

## Supported versions

Only the [latest release](https://github.com/danishgitt/wifimerger/releases/latest) gets fixes.

## What matters most

WiFiMerger runs with administrator or root rights, so these are the parts to look at:

- **macOS:** `sudo wifimerger install` copies the binary to `/usr/local/bin/wifimerger` and adds
  `/etc/sudoers.d/wifimerger`, which lets your user run exactly `wifimerger tray` and `wifimerger cleanup` as
  root without a password. Its state lives in the root-owned `/var/run/wifimerger`. Ways to turn that into
  more than it should allow are in scope.
- **Linux:** the binary is given `CAP_NET_ADMIN` and `CAP_NET_RAW` with `setcap`.
- **Windows:** the installer and the elevated tray.
- Anything that lets a normal user run code as root or admin, read or write files through the root
  process, or leave the machine without a working network after a crash.

WiFiMerger is not a VPN. Your traffic goes straight out of each adapter and is not encrypted by WiFiMerger.
That is by design and not a vulnerability.
