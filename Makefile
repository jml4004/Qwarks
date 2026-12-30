SHELL := /bin/bash
include distro.conf

BUILD_DIR := shell/build
FILES_BUILD_DIR := apps/files/build
TERMINAL_BUILD_DIR := apps/terminal/build
EDITOR_BUILD_DIR := apps/editor/build
CALC_BUILD_DIR := apps/calculator/build
PHOTOS_BUILD_DIR := apps/photos/build
MUSIC_BUILD_DIR := apps/music/build
VIDEOS_BUILD_DIR := apps/videos/build
SETTINGS_BUILD_DIR := apps/settings/build
MONITOR_BUILD_DIR := apps/monitor/build
STORE_BUILD_DIR := apps/store/build
CAPTURE_BUILD_DIR := apps/capture/build
CLOCK_BUILD_DIR := apps/clock/build
NOTES_BUILD_DIR := apps/notes/build
ARCHIVE_BUILD_DIR := apps/archive/build
WELCOME_BUILD_DIR := apps/welcome/build

ALL_APP_BUILD_TARGETS := \
	build-files build-terminal build-editor build-calculator \
	build-photos build-music build-videos build-settings \
	build-monitor build-store build-capture build-clock \
	build-notes build-archive build-welcome

.PHONY: help deps-shell deps-iso build-shell build-all run-preview run-login-preview run-shell \
	build-files run-files build-terminal run-terminal build-editor run-editor \
	build-calculator run-calculator build-photos run-photos build-music run-music \
	build-videos run-videos build-settings run-settings build-monitor run-monitor \
	build-store run-store build-capture run-capture build-clock run-clock \
	build-notes run-notes build-archive run-archive build-welcome run-welcome build-deb build-iso test-qemu clean

help:
	@echo "$(DISTRO_NAME) ($(DISTRO_ID) $(DISTRO_VERSION)) — Debian $(DEBIAN_SUITE) [$(DEBIAN_ARCH)]"
	@echo ""
	@echo "Targets:"
	@echo "  make deps-shell         Install Qt 6 / CMake / LayerShellQt build deps on Debian"
	@echo "  make deps-iso           Install live-build / Debian packaging / QEMU deps"
	@echo "  make build-shell        Compile qwarks-shell locally"
	@echo "  make build-all          Compile qwarks-shell and all 15 native Qwarks apps"
	@echo "  make run-preview        Run qwarks-shell in interactive windowed preview mode"
	@echo "  make run-login-preview  Preview the Qwarks SDDM Qt 6 login screen locally"
	@echo "  make run-shell          Run qwarks-shell in Wayland layer-shell mode (inside Wayfire)"
	@echo "  make build-files        / run-files       Native Qt 6 File Explorer"
	@echo "  make build-terminal     / run-terminal    Native Qt 6 Terminal Emulator"
	@echo "  make build-editor       / run-editor      Native Qt 6 Text & Code Editor"
	@echo "  make build-calculator   / run-calculator  Native Qt 6 Calculator"
	@echo "  make build-photos       / run-photos      Native Qt 6 Photo Editor"
	@echo "  make build-music        / run-music       Native Qt 6 Music Player"
	@echo "  make build-videos       / run-videos      Native Qt 6 Video Player"
	@echo "  make build-settings     / run-settings    Native Qt 6 System Settings"
	@echo "  make build-monitor      / run-monitor     Native Qt 6 System Monitor"
	@echo "  make build-store        / run-store       Native Qt 6 Software Center"
	@echo "  make build-capture      / run-capture     Native Qt 6 Screenshot & Screen Recorder"
	@echo "  make build-clock        / run-clock       Native Qt 6 Clock, Alarms & Timers"
	@echo "  make build-notes        / run-notes       Native Qt 6 Markdown Notebook"
	@echo "  make build-archive      / run-archive     Native Qt 6 Archive Manager"
	@echo "  make build-welcome      / run-welcome     Native Qt 6 First-Run Welcome & App Installer"
	@echo "  make build-deb          Build qwarks-shell & qwarks-desktop .deb packages"
	@echo "  make build-iso          Build bootable Debian Testing Live ISO (requires root)"
	@echo "  make test-qemu          Boot the built ISO in QEMU"
	@echo "  make clean              Remove local build artifacts"

deps-shell:
	sudo apt-get update
	sudo apt-get install -y \
		build-essential cmake ninja-build pkg-config \
		qt6-base-dev qt6-declarative-dev qt6-wayland-dev qt6-svg-dev \
		qt6-multimedia-dev liblayershellqtinterface-dev \
		qml6-module-qtquick qml6-module-qtquick-controls \
		qml6-module-qtquick-layouts qml6-module-qtquick-window \
		qml6-module-qtquick-effects qml6-module-qtquick-templates \
		qml6-module-qtmultimedia \
		qt6-wayland libqt6svg6 papirus-icon-theme fonts-inter

deps-iso:
	sudo apt-get update
	sudo apt-get install -y \
		live-build debhelper devscripts dpkg-dev fakeroot \
		squashfs-tools xorriso mtools dosfstools \
		qemu-system-x86 ovmf

build-shell:
	cmake -S shell -B $(BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(BUILD_DIR)

build-all: build-shell $(ALL_APP_BUILD_TARGETS)

run-preview: build-shell
	./$(BUILD_DIR)/qwarks-shell --preview

run-login-preview: build-shell
	./$(BUILD_DIR)/qwarks-shell --login-preview

run-shell: build-shell
	./$(BUILD_DIR)/qwarks-shell

build-files:
	cmake -S apps/files -B $(FILES_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(FILES_BUILD_DIR)

run-files: build-files
	./$(FILES_BUILD_DIR)/qwarks-files

build-terminal:
	cmake -S apps/terminal -B $(TERMINAL_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(TERMINAL_BUILD_DIR)

run-terminal: build-terminal
	./$(TERMINAL_BUILD_DIR)/qwarks-terminal

build-editor:
	cmake -S apps/editor -B $(EDITOR_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(EDITOR_BUILD_DIR)

run-editor: build-editor
	./$(EDITOR_BUILD_DIR)/qwarks-editor

build-calculator:
	cmake -S apps/calculator -B $(CALC_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(CALC_BUILD_DIR)

run-calculator: build-calculator
	./$(CALC_BUILD_DIR)/qwarks-calculator

build-photos:
	cmake -S apps/photos -B $(PHOTOS_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(PHOTOS_BUILD_DIR)

run-photos: build-photos
	./$(PHOTOS_BUILD_DIR)/qwarks-photos

build-music:
	cmake -S apps/music -B $(MUSIC_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(MUSIC_BUILD_DIR)

run-music: build-music
	./$(MUSIC_BUILD_DIR)/qwarks-music

build-videos:
	cmake -S apps/videos -B $(VIDEOS_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(VIDEOS_BUILD_DIR)

run-videos: build-videos
	./$(VIDEOS_BUILD_DIR)/qwarks-videos

build-settings:
	cmake -S apps/settings -B $(SETTINGS_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(SETTINGS_BUILD_DIR)

run-settings: build-settings
	./$(SETTINGS_BUILD_DIR)/qwarks-settings

build-monitor:
	cmake -S apps/monitor -B $(MONITOR_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(MONITOR_BUILD_DIR)

run-monitor: build-monitor
	./$(MONITOR_BUILD_DIR)/qwarks-monitor

build-store:
	cmake -S apps/store -B $(STORE_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(STORE_BUILD_DIR)

run-store: build-store
	./$(STORE_BUILD_DIR)/qwarks-store

build-capture:
	cmake -S apps/capture -B $(CAPTURE_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(CAPTURE_BUILD_DIR)

run-capture: build-capture
	./$(CAPTURE_BUILD_DIR)/qwarks-capture

build-clock:
	cmake -S apps/clock -B $(CLOCK_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(CLOCK_BUILD_DIR)

run-clock: build-clock
	./$(CLOCK_BUILD_DIR)/qwarks-clock

build-notes:
	cmake -S apps/notes -B $(NOTES_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(NOTES_BUILD_DIR)

run-notes: build-notes
	./$(NOTES_BUILD_DIR)/qwarks-notes

build-archive:
	cmake -S apps/archive -B $(ARCHIVE_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(ARCHIVE_BUILD_DIR)

run-archive: build-archive
	./$(ARCHIVE_BUILD_DIR)/qwarks-archive

build-welcome:
	cmake -S apps/welcome -B $(WELCOME_BUILD_DIR) -G Ninja -DCMAKE_BUILD_TYPE=Release
	cmake --build $(WELCOME_BUILD_DIR)

run-welcome: build-welcome
	./$(WELCOME_BUILD_DIR)/qwarks-welcome

build-deb:
	mkdir -p dist/debs
	chmod +x shell/debian/rules apps/debian/rules
	cd shell && dpkg-buildpackage -us -uc -b
	cd apps && dpkg-buildpackage -us -uc -b
	mv -f qwarks-*.deb qwarks-*.buildinfo qwarks-*.changes dist/debs/ 2>/dev/null || true
	@echo "Built packages in dist/debs/:"
	@ls -lh dist/debs/*.deb

build-iso:
	sudo ./iso/build-iso.sh

test-qemu:
	./iso/test-qemu.sh

clean:
	rm -rf $(BUILD_DIR) $(FILES_BUILD_DIR) $(TERMINAL_BUILD_DIR) $(EDITOR_BUILD_DIR) \
		$(CALC_BUILD_DIR) $(PHOTOS_BUILD_DIR) $(MUSIC_BUILD_DIR) $(VIDEOS_BUILD_DIR) \
		$(SETTINGS_BUILD_DIR) $(MONITOR_BUILD_DIR) $(STORE_BUILD_DIR) $(CAPTURE_BUILD_DIR) \
		$(CLOCK_BUILD_DIR) $(NOTES_BUILD_DIR) $(ARCHIVE_BUILD_DIR) $(WELCOME_BUILD_DIR) dist/ iso/work/
	rm -f qwarks-*.deb qwarks-*.buildinfo qwarks-*.changes
