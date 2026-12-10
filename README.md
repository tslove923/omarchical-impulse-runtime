# Omarchical Impulse — Control Center

The Illogical Impulse control center, running alongside Omarchy without replacing
its bar, window manager, or desktop.

Plugin ID: `omarchical-impulse.control-center`.

## What it does

- Opens an Android-style quick-settings panel by hovering over the ii bar icon
  for 400 ms or clicking it.
- Provides in-panel Wi-Fi, Bluetooth, microphone, volume, and night-light controls.
- Includes notifications, a calendar, a persistent to-do list, and editable world
  clocks. Use the panel's edit mode to choose from 17 quick-toggle types.
- Hosts the shared runtime used by the companion
  [MPRIS](https://github.com/tslove923/omarchy-ii-mpris-indicator) and
  [Workspaces](https://github.com/tslove923/omarchy-ii-workspaces) plugins.

The calendar is a local month view, not a cloud-calendar integration. Device
controls depend on the corresponding system services and hardware.

## How it works

Omarchy loads a small bar button and a runtime service. The service starts one
separate Quickshell process containing the actual upstream Illogical Impulse
components, with its own QML namespace and private configuration. It does not
start a second desktop, wallpaper manager, or full bar.

The panel supplies the notification server while enabled. Installation hands
notification ownership over from Omarchy; unrelated notification daemons are
reported as conflicts rather than killed. Companion widgets share this process
instead of each starting their own shell.

## Install

Requires Linux with an active Omarchy/Hyprland desktop and Quickshell. Run as your
normal desktop user from a permanent checkout:

```sh
git clone https://github.com/tslove923/omarchy-ii-control-center.git
cd omarchy-ii-control-center
./bin/install --packages
```

`--packages` installs missing official Arch dependencies, original fonts, and a
private Python environment through the normal package-manager prompts. Use
`./bin/install` if dependencies are already installed. The installer preserves a
configuration backup and refuses to overwrite an unrelated plugin directory.

NetworkManager, BlueZ, PipeWire, and other backends must be available for their
respective controls. Optional tools and services are listed in
[Dependencies](docs/DEPENDENCIES.md).

## Configuration and data

Add or position **Omarchical Impulse Control Center** in Omarchy's bar settings.
The panel's own edit mode configures quick toggles and world clocks.

The default private profile is `~/.local/state/omarchy/ii-native/`. It contains
panel settings, to-dos, clocks, notification history, and the runtime log;
Omarchy's own configuration is kept separate. `II_NATIVE_HOME` selects a different
profile. This data path intentionally stays stable across plugin-name changes.

```sh
./bin/ii-control-center status
./bin/ii-control-center open
./bin/ii-control-center close
./bin/uninstall
```

Uninstall restores the settings recorded by the installer while preserving newer
unrelated edits and user data. See [Installation details](docs-INSTALL-NOTES.md).

## Source and development

The upstream shell is vendored from
[end-4/dots-hyprland](https://github.com/end-4/dots-hyprland), with pinned source
hashes, original licenses, and documented integration patches under `provenance/`.
Additional clock and media components come from the attributed fork recorded
there. Canonical adapters live under `native/`; packaged module copies are
byte-checked against them.

```sh
python3 tests/verify-source.py
python3 tests/test-profile.py
python3 tests/test-installer.py
```

This is development software. Tested behavior and remaining limitations are
recorded in [Verification](docs/VERIFICATION.md) and the
[Release checklist](docs/PUBLIC-RELEASE-CHECKLIST.md), including unresolved
panel-open and Cava archive-smoke checks. There is no tagged stable release.
