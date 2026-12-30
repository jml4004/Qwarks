# Qwarks

A lightweight, clean Linux distribution based on **Debian Testing** (`amd64`), featuring a custom **Qt 6 / QML Wayland desktop shell** modeled after the Deepin Desktop Environment's aesthetic and ergonomics—without DDE's heavy background daemons or extra services.

## Architecture

| Layer | Choice | Why |
| :--- | :--- | :--- |
| **Base OS** | Debian `testing` (`amd64`) | Rolling freshness without Sid's daily transition breakage |
| **Wayland Compositor** | **Wayfire** | Ultra-lightweight `wlroots` compositor with native Kawase blur, smooth animations, and rounded corners |
| **Desktop Shell** | **`qwarks-shell`** (C++ / Qt 6 / QML + `LayerShellQt`) | Custom floating Fashion Dock, Launcher overlay, and Deepin-style slide-out Control Center |
| **System Plumbing** | PipeWire (`wpctl`), NetworkManager (`nmcli`), BlueZ, `brightnessctl`, systemd-logind | Standard Linux daemons—no custom Go/DConfig daemon stack |
| **Display Manager** | SDDM (Wayland) | Native Qt 6 ecosystem fit |
| **Installer** | Calamares | Clean, themeable live installer |
| **ISO Pipeline** | Debian `live-build` + GitHub Actions | Reproducible hybrid UEFI/BIOS bootable `.iso` |

## Project Layout

- `distro.conf` — Central distro metadata (name, suite, architecture, mirror)
- `shell/` — Custom Qt 6 / QML desktop shell (`qwarks-shell`), SDDM login theme (`shell/sddm-theme/`), Wayfire session config, and Debian packaging (`shell/debian/`)
- `apps/files/` — Native Qt 6 / QML File Explorer (`qwarks-files`)
- `apps/terminal/` — Native Qt 6 / QML Wayland Terminal Emulator (`qwarks-terminal`)
- `apps/editor/` — Native Qt 6 / QML Text & Code Editor (`qwarks-editor`)
- `apps/calculator/` — Native Qt 6 / QML Standard, Scientific & Programmer Calculator (`qwarks-calculator`)
- `apps/photos/` — Native Qt 6 / QML Photo Viewer & Editor (`qwarks-photos`)
- `apps/music/` — Native Qt 6 / QML Music Player (`qwarks-music`: Local, Radio, Jellyfin, Navidrome/Subsonic, Spotify Connect & MPRIS2)
- `apps/videos/` — Native Qt 6 / QML Video Player (`qwarks-videos`: Local HD, Network Streams, Playlist, Subtitles & Snapshots)
- `apps/settings/` — Native Qt 6 / QML System Settings (`qwarks-settings`: Appearance, Display, Network, Bluetooth, Sound, Power, Shortcuts & About)
- `apps/monitor/` — Native Qt 6 / QML System Monitor (`qwarks-monitor`: Live CPU/RAM/Swap/Network sparklines, Disks & Process Manager)
- `apps/store/` — Native Qt 6 / QML Software Center (`qwarks-store`: Curated Debian Testing catalog, live APT search, Installed & System Updates)
- `apps/capture/` — Native Qt 6 / QML Screenshot & Screen Recorder (`qwarks-capture`: Fullscreen/Region/Delay via `grim`/`slurp`, recording via `wf-recorder`, Clipboard & Photos handoff)
- `apps/clock/` — Native Qt 6 / QML Clock (`qwarks-clock`: World Clocks, Alarms, Stopwatch with laps, Timers & D-Bus notifications)
- `apps/notes/` — Native Qt 6 / QML Markdown Notebook (`qwarks-notes`: 3-pane folders/notes, Write/Split/Preview, auto-saving `.md` files)
- `apps/archive/` — Native Qt 6 / QML Archive Manager (`qwarks-archive`: Inspect, extract & create `.zip`, `.tar.*`, and `.7z` archives)
- `apps/welcome/` — Native Qt 6 / QML First-Run Welcome Popup (`qwarks-welcome`: Theme picker + curated Browser, Office, Communication, Creative & Dev app installer)
- `iso/` — Debian Testing `live-build` configuration, package lists, branding hooks, wallpaper, and QEMU runner
- `.github/workflows/build-iso.yml` — Automated `amd64` `.deb` and Live ISO build pipeline

## Quick Start

### 1. Build and Preview the Desktop Shell Locally
You can compile and visually test `qwarks-shell` directly in a desktop preview window on any Linux machine (including ARM64):

```bash
make deps-shell
make run-preview
```

### 2. Build Debian Packages (`.deb`)
```bash
make build-deb
```
This produces two packages in `dist/debs/`:
- `qwarks-shell` — The Qt 6 / QML desktop shell binary and Wayfire session files
- `qwarks-desktop` — Metapackage pulling in Wayfire, `qwarks-shell`, PipeWire, NetworkManager, icons, and fonts

### 3. Build the Bootable Debian Testing `amd64` ISO
On an `amd64` Debian/Ubuntu host (or automatically via GitHub Actions):

```bash
make deps-iso
make build-iso
make test-qemu
```

> **Note for ARM64 hosts:** You can test an `arm64` ISO natively with `sudo DEBIAN_ARCH=arm64 ./iso/build-iso.sh`, or push to GitHub to let `.github/workflows/build-iso.yml` build the `amd64` ISO cleanly on an `x86_64` runner.

## Roadmap
- [x] Project structure & Debian Testing `live-build` pipeline
- [x] Starter `qwarks-shell` (Floating Dock, App Launcher, Slide-out Control Center, Light/Dark frosted glass theme)
- [ ] Window taskbar integration (`wlr-foreign-toplevel-management` protocol)
- [x] Notification daemon (`org.freedesktop.Notifications` over D-Bus)
- [x] Volume/Brightness/Mic OSD popups (`org.qwarks.Shell.OSD` over D-Bus & Wayfire keys)
- [x] Custom frosted-glass SDDM Qt 6 login screen (`make run-login-preview`)
- [ ] Lockscreen
- [x] Custom native Qt 6 File Explorer (`qwarks-files` via `make run-files`)
- [x] Custom native Qt 6 Terminal Emulator (`qwarks-terminal` via `make run-terminal`)
- [x] Custom native Qt 6 Text & Code Editor (`qwarks-editor` via `make run-editor`)
- [x] Custom native Qt 6 Calculator (`qwarks-calculator` via `make run-calculator`)
- [x] Custom native Qt 6 Photo Editor (`qwarks-photos` via `make run-photos`)
- [x] Custom native Qt 6 Music Player (`qwarks-music` via `make run-music`)
- [x] Custom native Qt 6 Video Player (`qwarks-videos` via `make run-videos`)
- [x] Custom native Qt 6 System Settings (`qwarks-settings` via `make run-settings`)
- [x] Custom native Qt 6 System Monitor (`qwarks-monitor` via `make run-monitor`)
- [x] Custom native Qt 6 Software Center (`qwarks-store` via `make run-store`)
- [x] Custom native Qt 6 Screenshot & Screen Recorder (`qwarks-capture` via `make run-capture`)
- [x] Custom native Qt 6 Clock, Alarms & Timers (`qwarks-clock` via `make run-clock`)
- [x] Custom native Qt 6 Markdown Notebook (`qwarks-notes` via `make run-notes`)
- [x] Custom native Qt 6 Archive Manager (`qwarks-archive` via `make run-archive`)
- [x] Custom native Qt 6 First-Run Welcome & App Installer (`qwarks-welcome` via `make run-welcome`)
