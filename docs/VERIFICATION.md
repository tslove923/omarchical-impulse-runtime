# Runtime split verification — 2026-12-10

The split keeps the original upstream UI; source hashes and packaged canonical
adapter equality are verified by tests/verify-source.py.

Observed on archultra using staged, isolated profiles and private session buses:

- MPRIS only, Workspaces only, and both: reduced runtime ready with matching
  source-build identity and exact selected feature set.
- Each combination with no notification owner and an existing owner: original
  owner unchanged; no Control Center IPC target; unselected bridge absent.
- Four real host-wrapper tests: runtime service, Control Center, MPRIS, Workspaces.
- Workspace model: synthetic occupancy, monitor conventions, icon fallback.
- Media fixture: metadata/style/transport/artwork activation passed, 50 Cava points.
- Full Control Center: panel open/close, notification persistence, Todo CRUD,
  reload and process-restart persistence passed on a private bus/profile.
- Supervisor lock-lifecycle regression: lock releases even while an engine helper survives.
- Local profile tests (4), installer/rollback/update checks (7), desktop scope (3).

These runs do not prove every hardware control, multi-monitor hotplug, physical
drag gesture, or long-term timing behavior. The earlier panel-open and zero-Cava
archive failures below are historical observations; the current focused runs
passed. There is no tagged stable release. File-only/rescan updates are not a
supported success condition: bin/install forces host+child restart and verifies
host PID, child build identity, and selected elements.

## Earlier combined-package verification (historical)

# Verification

## Live deployment, 2026-12-08

The replacement was subsequently installed on the intended Omarchy laptop.
The native runtime reported ready, the actual sidebar opened, its icon replaced
the previous plugin's bar entry, and the native process—not the Omarchy host—
owned `org.freedesktop.Notifications`. A real test notification persisted in the
upstream notification history. The previous configuration and rollback record
were preserved.

This exposed a gap in the original isolated tests: unloading Omarchy's
notification service did not release Quickshell's process-level bus name.
The failed first installation was rolled back. A targeted installer fallback
now verifies the owner PID/command line is the Omarchy host, enables the native
service, then uses the supported shell restart for the handoff. The retry
succeeded. A new mock regression test covers the verified-owner restart and
continues to reject unrelated owners without restarting or killing them.

Four missing packages were installed at the versions already recorded in the
host's package database. Two required Arch archive downloads after the normal
mirror returned 404s; package-signature validation remained enabled. No package
database refresh or whole-system upgrade was performed. The private Python
environment and exact-font setup completed successfully.

The original isolated verification results below describe the pre-deployment
checks; statements that production was not modified apply to those checks.

## Original isolated verification

Observed results from a Linux/Omarchy environment using Quickshell 0.3.2 and
Qt 6.12. Tests were isolated from the desktop notification bus and user ii data.
The production plugin was **not** enabled and the production shell was **not**
restarted as part of verification.

## Results

| Check | Observed result |
| --- | --- |
| Upstream provenance and plugin wiring | PASS: 934 tracked upstream files, 3 documented integration adaptations, 22 relative QML imports resolved; original icon and manifest entrypoints verified. |
| First-run profile and migration | PASS: copy valid previous todos once, preserve later edits, reject invalid source without modification, isolate test profiles and refuse foreign runtime symlinks. |
| Installer lifecycle mocks | PASS: install/notification handoff/rollback, newer unrelated config preserved, doctor failure before shell mutations, runtime-readiness failure retaining rollback state, conflicting notification daemon rejection, and explicit dependency installer arguments. |
| Omarchy manifest validation | PASS using the installed Omarchy validator against the staged checkout. |
| Wrapper QML parsing | PASS for `ui/Bar.qml` and `ui/Runtime.qml` using Qt's `qmlformat`, without modifying files. |
| Actual host wrapper creation | PASS: a temporary host root containing the installed `Ui`, `Commons`, and `services` loaded both actual plugin wrappers through Quickshell's `qs.Ui` resolver. A fake child received the correct absolute launcher path and `serve` argument; controlled exit 7 incremented the real Runtime retry counter to 1. |
| Passive original component loading | PASS: 17 upstream models + 17 Android tiles + 5 dialogs + calendar and todo widget (41 objects); dialog dismissal checked, no actions invoked. Test stubs intercepted hardware-changing initialization. |
| Native upstream shell readiness and IPC | PASS: private original ii runtime reported ready and panel state changed `false → true → false` across open/close IPC calls. |
| Notification ownership and persistence | PASS: the private ii notification server answered `GetServerInformation`, received the test notification, and persisted its original app name and summary. The desktop's notification owner was untouched. |
| Todo backend | PASS: upstream Todo create/update/complete/delete/refresh behavior and persistence across a separate process restart. |
| Upstream color generation | PASS: actual upstream Python generator completed dark, light, and default-mode generation, each producing 58 nonempty colors. |
| Runtime error scan | PASS: successful native smoke logs contained no missing QML types/imports, non-existent-property assignments, `TypeError`, or `ReferenceError`. |

Static `qmllint` resolved the standalone Runtime wrapper. For the Bar wrapper,
plain `qmllint` cannot resolve Quickshell's virtual `qs.Ui` root just by adding
`-I /usr/share/omarchy/shell`; this limitation was addressed by the **actual
Quickshell host-resolver test**, not by suppressing a load failure.

## Reproduce

From the checkout, without a desktop session:

```sh
python3 tests/verify-source.py
python3 tests/test-installer.py
python3 tests/test-profile.py
```

The actual upstream generator test needs the private pinned Python environment
created by `bin/setup-dependencies --install` (or an explicitly selected existing
environment). It skips rather than silently substituting a mock if unavailable:

```sh
python3 tests/test-colors.py
# Or: ILLOGICAL_IMPULSE_VIRTUAL_ENV=/path/to/pinned/venv python3 tests/test-colors.py
```

On an Omarchy Linux installation, validate the real host wrapper integration
without enabling this plugin or launching its real runtime:

```sh
bash tests/wrapper-smoke.sh "$PWD"
# Optional second argument selects a different installed Omarchy shell root.
```

That script uses a fresh temporary host root, private D-Bus session, offscreen Qt
platform, and fake Python child. Raw logs remain in its printed `/tmp` directory,
not in the checkout. The wrapper harness was exercised successfully during
verification; the packaged script also passed shell syntax checking.

With the dependencies installed and an active Omarchy/Hyprland session, run the
native upstream runtime smoke on a private notification bus and private profile:

```sh
bash tests/isolated-smoke.sh "$PWD"
```

This opens and closes an actual isolated ii sidebar and verifies notification
persistence and Todo behavior. It may attempt a screenshot; screenshot failure
on an inactive display is bounded and does not pretend to verify appearance.
It does not install or enable the plugin. Artifacts and logs remain in the
printed temporary directory. Read the script before running it if opening a
panel during a desktop session is undesirable.

## Observed backend limitations and upstream warning

The passive component test reported an unavailable power-profile daemon on the
test machine (its service was masked). The tile loaded, but a profile switch is
not claimed to work on that host. No daemon state was changed.

A nonfatal upstream `FloatingActionButton`/`Revealer` implicit-height binding-loop
warning was observed while creating the standalone Todo widget in the passive
probe. The original source was retained; actual Todo CRUD and persistence checks
passed independently. First-run missing-cache/state and optional-translation
FileView messages are also expected on fresh profiles.

The passive probe supplies inert WARP and display-control commands. It creates
and dismisses original components, rather than actually enrolling a VPN,
changing a display's color temperature, or operating the tested hardware.

```sh
bash tests/components-smoke.sh "$PWD"
```

## What these checks do not establish

- No screenshot was obtained: the test output was powered off, so visual parity
  was **not** verified from pixels. Reusing the provenance-checked upstream QML
  establishes the source identity, not an observed screenshot comparison.
- Physical interactions with every toggle were not exercised. Wi-Fi/Bluetooth
  connections, brightness devices, power profiles, audio effects, recording,
  OCR, virtual keyboard, Cloudflare WARP, and similar hardware/service-backed
  functions still depend on the actual machine and installed services.
- The calendar is the original upstream component and was loaded in the native
  panel; every date-navigation interaction was not separately driven.
- Actual production installation and restoration of the desktop's notification
  owner were not performed. Installer transitions were tested with isolated
  mocks; the installed Omarchy API implementation was independently inspected,
  and its manifest/QML integration was tested without mutating production state.
- Optional providers and remote services were not claimed operational merely
  because their original upstream buttons loaded.

Raw machine-specific logs, hostnames, network addresses, and desktop screenshots
are intentionally not included in the published verification artifacts.

## 2026-12-08 clocks and native MPRIS

- Provenance: 934 base files, one byte-identical original fork clock extension;
  eight documented adapted files including startup and four fork MPRIS sources.
- Original six clocks resolved real timezone values and sorted by UTC offset.
- Edit-mode clock submenu uses original WindowDialog/primitives. Isolated actual
  Wayland test instantiated the original sidebar and editor, added/removed a
  timezone, rejected duplicate/injection-shaped zone input, and checked defaults.
- MPRIS: actual original four QML components, private D-Bus fixture transport
  play/next/previous, local artwork download/cache, and 50 Cava points passed.
- Actual Omarchy imports on Wayland verified bridge geometry and width negotiation.
- Combined isolated runtime passed panel open/close, notification delivery and
  persistence, todo CRUD/reload/restart-persistence. Live deployment results are
  recorded below; earlier “not performed” notes describe the initial build only.

Live update on archultra: installed both plugins and retained the old MPRIS slot
and settings with incremental rollback. Omarchy refused a full restart because
the session was locked; used supported rescan/reload, and restarted only this
plugin's own native child. The shared runtime reports ready and nativeMedia IPC
receives host geometry heartbeats. No unlock or lock bypass was attempted.
Display remained powered off. A visual check of the new editor on the production
screen remains unverified; actual Wayland component/load and behavior tests passed.

Repeatable clock editor test:

```sh
bash tests/world-clock-editor-smoke.sh "$PWD"
```

This checks an added clock survives a new process, removal is flushed to disk,
and rapid add/remove saves coalesce correctly. Artifacts include both process logs
and the final six-clock JSON. Fixture changes are confined to temporary profiles.

## Fullscreen surface visibility — 2026-12-10

Host adapters now forward the bar window's visibility and per-screen
`underFullscreen` flag through explicit hide IPC. Native widgets retain overlay
stacking above the host bar but unmap while that bar is hidden or under fullscreen;
normal geometry updates restore them. The upstream UI is unchanged.

Both real-host wrapper regressions drive fullscreen on/off while the host window
stays mapped and require geometry → hide → geometry.
`tests/bar-visibility-smoke.py` checks the actual native layer surfaces disappear
and return through the compositor on a private bus/profile, without changing
application fullscreen state, playback, or workspaces.

## Workspace orientation round trips — 2026-12-13

Reproduced stale Qt Grid measurements in the reused upstream workspace item:
after horizontal → vertical → horizontal, label/icon rows retained a 46px pitch
instead of 18px. The native adapter now recreates the original upstream renderer
on orientation changes and keeps slot pitch independent of temporary host sizes.
The host adapter reserves length on the correct axis for side bars.

`tests/workspace-orientation-smoke.py` passed three private-profile cycles of
top → left → top → right → top (15 states), checking every original background,
label and icon delegate position. Host orientation dimensions, fullscreen
hide/restore, model behavior, and source/packaged-copy checks also passed. No
application, workspace or production bar-position changes were used by tests.

## Independent native clock — 2026-12-18

Added clock feature selection and incremental trevor.ii-clock migration. Original
ClockWidget, VerticalClockWidget and ClockWidgetPopup provide the UI and services.
Optional format and nativeSlot properties retain upstream defaults; popup placement
is screen/edge-local only when a native slot is supplied. Readable clock-host.patch
and SHA256 records cover every modified upstream file.

Clock-only and combined selections passed with/without an existing notification
owner. Eighteen top/side/bottom states preserve stable horizontal dimensions.
Real Omarchy imports pass reserved-axis sizing and fullscreen hide/restore.
Original popup construction passes top/left/right/bottom anchors and hide using
synthetic hover, without pointer injection or production layout changes.
Physical pointer hover/drag and multiple-monitor hotplug remain unverified.
