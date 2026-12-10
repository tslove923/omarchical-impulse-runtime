# ii Native Control Center for Omarchy

**The real Illogical Impulse Quickshell sidebar—not an Omarchy-styled recreation.**

This is the current native implementation on `main` of
[omarchy-ii-control-center](https://github.com/tslove923/omarchy-ii-control-center).
The previous adapted implementation is preserved on the
[`deprecated` branch](https://github.com/tslove923/omarchy-ii-control-center/tree/deprecated).
The plugin ID is now `trevor.ii-native-control-center`; existing installations
should use the migration-aware installer below rather than updating files in place.

**Development status:** this is the current implementation, not a tagged stable
release. See the [release checklist](docs/PUBLIC-RELEASE-CHECKLIST.md) for known
coverage gaps, including physical drag/drop and fresh-profile lifecycle tests.
It keeps that plugin's exact SVG icon and 400 ms hover-to-open behavior, but runs
the original [Illogical Impulse](https://github.com/end-4/dots-hyprland) Android
control center in its own Quickshell process. Omarchy retains its bar and desktop.

## What is reused

- The original `SidebarRight` / `SidebarRightContent`, Android tile grid and
  drag/edit layout, styling, animations, and fonts.
- The original notification server, popup UI, notification history and actions.
- The original in-panel Wi-Fi, Bluetooth, audio-input/output and night-light
  dialogs—not substitute external dialogs.
- Trevor’s original six-city world-clock card, with a new edit-mode submenu for
  searching IANA timezones, adding clocks and removing clocks. Clock data persists
  in `config/illogical-impulse/world-clocks.json` in the private profile.
- The original calendar, persistent todo list, and every upstream quick-toggle
  model, including the supporting screen-snipping, keyboard and session panels.

There are no replacement Config/Appearance/Network/Notification service stubs.
The upstream Android layout defaults to six tiles; its pencil/edit mode exposes
all 17 available toggle types. The calendar is upstream's local month calendar,
not a cloud-calendar account integration.

## Install

Use an Arch/Omarchy **desktop session**, as the desktop user, with this checkout
at a permanent path. Quickshell must already be installed (as on current Omarchy).

```sh
git clone --branch main https://github.com/tslove923/omarchy-ii-control-center.git
cd omarchy-ii-control-center
./bin/install --packages
```

`--packages` installs missing official Arch dependencies, the private Python
environment and checksum-verified original fonts. It prompts through the normal
package manager. It does not start privileged services or enroll a VPN account.
If all dependencies are already present, use `./bin/install` instead.

The installer validates the plugin, backs up the shell configuration, disables
the previous control-center plugin, and adds **ii Native Control Center** to the
right side of the bar. Hover the retained ii icon to open; click to toggle.

**Notification ownership:** the installer disables Omarchy's built-in
`omarchy.notifications` while ii is active. The genuine upstream notification
server needs that D-Bus name; two notification daemons cannot own it together.
An unrelated running mako/dunst daemon is reported as a conflict, never killed.
The old plugin and prior Omarchy notification setting are restored on uninstall.
If Quickshell retains the old notification registration after disabling its
service, the installer verifies the owner is the Omarchy shell and performs one
standard shell restart for the handoff. Applications remain open.

Hardware/service-dependent features still need their normal backends: for
example BlueZ, NetworkManager, PipeWire, and an available brightness device.
The OSK needs a correctly configured `ydotoold`; WARP needs separate installation
and enrollment. See [dependencies](docs/DEPENDENCIES.md) before expecting those
tiles to perform host-specific actions.

## Uninstall / rollback

```sh
./bin/uninstall
```

Rollback restores the prior plugin placement/settings and notification owner,
preserving unrelated changes made since installation. It retains todos,
notification history, configuration and backups. The original repository and
checkout are never deleted. [Installation details](docs-INSTALL-NOTES.md).

## Runtime and data

One Omarchy service owns one upstream child process, independent of how many
monitors show the bar. Open/close commands use upstream's own sidebar IPC.

```sh
./bin/ii-control-center status
./bin/ii-control-center open
./bin/ii-control-center close
```

Default private profile:

```text
~/.local/state/omarchy/ii-native/
  config/illogical-impulse/config.json
  state/quickshell/user/todo.json
  cache/quickshell/notifications/notifications.json
  runtime.log
```

The base honors the original `XDG_STATE_HOME`; `II_NATIVE_HOME` can explicitly
select an isolated profile. On first preparation of the default profile, valid
todos from the old plugin are **copied**, never moved or removed. Existing new
todos are never overwritten; explicitly isolated profiles do not import personal
data. Runtime XDG configuration is separate from Omarchy and any other ii install.

## Source identity

The complete upstream shell tree is vendored at commit
`21733c3ca7f4edc20faafedea844dc96002c6f7f`, including the rounded-polygon submodule
at `e31ec4cb4ebf6a46b267f5c42eabf6874916fa16`. Source hashes are recorded in
[provenance/upstream.json](provenance/upstream.json).

Integration changes are hash-locked in `provenance/integration-patches.json`:
startup selection, notification config-key correction, shell-only theme hook,
and mounting the clock editor. The unchanged `WorldClocks.qml` comes from
Trevor's public fork at `3dbe1333f02f0b78080eaae4ff6026e4579f642f`;
`provenance/extensions.json` records its exact source and hash.

The companion [native MPRIS plugin](https://github.com/tslove923/omarchy-ii-mpris-indicator) mounts the actual
fork `Media`, `MediaControls`, `PlayerControl` and `MprisController` in this same
runtime. The host reserves bar geometry only; original QML paints the media UI.
The original popup, transport controls and Cava visualizer remain intact. Only
album-art command execution is changed to an argv-safe downloader. Fork hashes,
base hashes and readable patches are retained. Custom namespace/geometry and
clock-editor code lives outside `vendor/ii` under `native/`.

```sh
python3 tests/verify-source.py
```

## Verification

Verified with actual Quickshell 0.3.2 on Omarchy/Qt 6.12 using isolated test
profiles and a private notification bus:

- Native sidebar readiness and open/close.
- Real notification delivery and persistence.
- Upstream todo CRUD, reload and persistence across process restart.
- Actual Omarchy wrapper creation and runtime launch/retry wiring.
- Passive creation of all 17 original tile types and their models, the five
  dialogs, calendar and todo widget (41 objects), without invoking actions.
- Installer/rollback safeguards and non-destructive todo migration.
- Actual upstream dark/light Material color generation.

The original panel was installed and visually checked on archultra. Physical
interaction with every hardware/service-backed tile is **not** claimed verified.
[Full verification and repeatable checks](docs/VERIFICATION.md).

## License / credits

Illogical Impulse and its original UI/services are by end-4 and contributors,
under [GPL-3.0](LICENSE). Retained third-party license notices are in
[provenance/licenses](provenance/licenses). This integration uses the same license.
The original ii icon is retained from the previous plugin; its source hash and
revision are recorded in [provenance/icon.json](provenance/icon.json).
