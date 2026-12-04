# Native runtime dependencies

Run `bin/setup-dependencies --check` for a read-only inventory. On the Omarchy
machine run `bin/setup-dependencies --install --aur` to install missing Arch
packages, the private Python environment and the two exact upstream UI fonts.
`--aur` only uses an already-installed `yay` or `paru`; no AUR helper is installed.
Package manager prompts remain interactive. This script is never run on launch.
It does not refresh Arch databases without upgrading, alter services, enroll
accounts, or grant access to input devices. Update your system normally first if
package repositories no longer match the locally cached package databases.

## Quickshell / Qt

The vendored upstream expects modern Quickshell APIs. Upstream's own build pins
Quickshell commit `4f508be500dea6e5732cc3d50382a0048b17e7b1`; `quickshell-git`
is the practical Arch/AUR installation option. An already installed `qs` is
preserved, not forcibly replaced. A version string alone is not a compatibility
test: confirm the control center starts without missing QML types.

Qt Quick, 5Compat, SVG, image formats, Multimedia, Positioning, Wayland and
VirtualKeyboard packages are installed alongside KDE Kirigami and syntax
highlighting, which upstream settings modules import. The native UI also needs
upstream's rounded-polygon QML submodule; it is supplied in the vendor tree.

## Feature requirements

| Feature | Dependencies / operational prerequisite |
| --- | --- |
| Wi-Fi / network dialog | NetworkManager and `nmcli`; a working authorization agent |
| Bluetooth | BlueZ service, adapter and authorization agent; hardware availability still applies |
| Audio / microphone / music source | PipeWire, WirePlumber, pipewire-pulse and `pactl` (`libpulse`) |
| Brightness | `brightnessctl`; `ddcutil` for supported external monitors and appropriate existing device permissions |
| Night light | `hyprsunset`; compositor must support its control protocol |
| Color picker | `hyprpicker`, clipboard support |
| Screen snip / edit | ImageMagick, wl-clipboard, `swappy`; Python image-region detection below |
| OCR / recording | Tesseract + English data, `wf-recorder` |
| Music recognition | `songrec`, PipeWire-Pulse source; online recognition service |
| EasyEffects | `easyeffects`, a usable PipeWire session; effects need your own preset/configuration |
| Power profile | Active `power-profiles-daemon`; available profiles depend on hardware |
| Keep awake / game mode / anti-flashbang | Quickshell Wayland / Hyprland APIs; shader assets are vendored |
| Notifications | Quickshell must own `org.freedesktop.Notifications`; another daemon cannot own it simultaneously |
| Calendar / To Do / timer | Local built-in calendar and JSON task/state files; no Google/calendar-account synchronization is implemented upstream |
| Session actions | Working logind/systemd session; lock uses `loginctl lock-session` and Omarchy's existing lock handler |

### On-screen keyboard: one-time host setup

The original OSK sends events through `ydotool`. Installing the package alone does
not establish a usable `ydotoold` socket. Inspect the installed package units
(`systemctl cat ydotool` and `systemctl --user cat ydotool`) and your distro's
uinput rules before selecting its supported daemon setup. The desktop user must
have access to that daemon's socket. If it is not the default socket, export the
matching `YDOTOOL_SOCKET` into the Hyprland/session environment before launching
the plugin. Do not make `/dev/uinput` world-writable. The installer intentionally
does not start a privileged input daemon or change input-device permissions.

### Cloudflare WARP: enrollment is separate

The WARP tile is genuine upstream UI, but a working VPN needs the optional AUR
`cloudflare-warp-bin`, an active `warp-svc`, and your own Cloudflare enrollment /
terms acceptance. Inspect its current state with `warp-cli status` and
`warp-cli registration show`; follow the installed CLI's instructions to enroll.
The dependency installer does not install or enable WARP or accept terms for you.
Upstream's tile can attempt `warp-cli registration new` if its status output
contains `Unable`; only enable/use this tile when that behavior is desired.
Package installation must never be reported as a working enrolled VPN.

## Private Python environment

`$XDG_DATA_HOME/omarchy-ii-native-control-center/venv` (default
`~/.local/share/omarchy-ii-native-control-center/venv`) is used by the launcher as
`ILLOGICAL_IMPULSE_VIRTUAL_ENV`. `uv` creates it with Python 3.12 if absent, preserving
an existing environment. It installs the relevant exact upstream requirements:

```
materialyoucolor==2.0.10
pillow==11.1.0
numpy==2.2.2
opencv-contrib-python==4.12.0.88
```

These come from upstream `sdata/uv/requirements.txt`. OpenCV/NumPy support region
detection; Pillow/materialyoucolor support the original Material color generator.
The original wrapper scripts explicitly source this venv; installing system
Python packages without setting the environment variable is insufficient.

## Exact fonts and provenance

The installer downloads fonts only from immutable commits, verifies SHA-256 and
installs them under the user's own font directory; existing system fonts remain
untouched. Font license texts are installed beside them.

| Font | Source commit | SHA-256 |
| --- | --- | --- |
| Google Sans Flex (upstream default UI font) | `end-4/google-sans-flex@251aa5abd30496368f634e54ce2a508fe5a2fdfa` | `2510a8b7a24beb1fe8163e9a49813ccfe96b5453444b9443d42665ca4fa320c9` |
| Material Symbols Rounded (real UI glyphs) | `google/material-design-icons@10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7` | `7e74e36533ccee12c2b81e75bfcf3ccf123d3bb7e7e46d65d94445f23db0c97c` |

Other upstream settings can request Readex Pro, Space Grotesk and JetBrains Mono
Nerd Font. Omarchy generally supplies a Nerd Font; install the optional font
families if using upstream reading/expressive settings that request them.

## Verification limits

`--check` checks packages, fonts, Python imports, executable availability and some
service state. It cannot certify Bluetooth pairing, backlight hardware, working
audio devices, an enrolled VPN, OSK input injection or suspend/hibernate support.
These require checks inside the actual logged-in Omarchy Wayland session.
