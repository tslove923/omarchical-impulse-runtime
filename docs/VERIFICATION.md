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
