# Working on Omarchical Impulse Runtime

## Non-negotiable product requirement

This plugin must run the **actual upstream Illogical Impulse Quickshell Android
control center**, not a similar-looking rewrite. Retain the original icon,
hover-to-open interaction, notification center, dialogs, calendar, todo service
and quick-toggle models. Do not replace upstream services with fake/stub
singletons or substitute native app windows for its in-panel dialogs.

## Architecture

- Omarchy loads only `ui/Runtime.qml`. The elements own their separate bar adapters.
- The headless service owns a separate Quickshell process rooted at `vendor/ii`. Each
  process therefore gets its correct, independent virtual `qs` namespace.
  Importing both full shells into one root is not equivalent.
- Internal plugin symlinks are rejected by current Omarchy validation. Canonical
  adapters live in `native/`; run `python3 bin/sync-native-modules` after editing
  them. The packaged `vendor/ii/modules/native*` directories must be byte-equal
  copies, enforced by `tests/verify-source.py`, never independent implementations.
- `vendor/ii/shell.qml` is the reduced startup adapter; never run upstream's
  original startup wholesale. It starts a second desktop and ConflictKiller.
- Preserve original UI code. Any unavoidable compatibility fixes must be small,
  documented and hash-locked in `provenance/integration-patches.json`, with
  original hashes in `provenance/upstream.json` and readable patches alongside.
- Native `WindowDialog` and its signal/loader dismissal contract are present in
  upstream. Missing host imports do not mean those widgets need reimplementing.
- This shell's private XDG profile must not overwrite Omarchy's config or a
  separate ii installation. External native apps recover their real XDG paths
  through `bin/native-command`.

## State and lifecycle

- Only one process may own `org.freedesktop.Notifications`. Use the supported
  Omarchy IPC handoff and incremental rollback; never kill an unrelated daemon.
- Inspect and preserve existing config. Do not restore an old whole shell.json
  over newer unrelated edits. Preserve rollback records until uninstall succeeds.
- Copy old todos only on the first default-profile preparation. Do not overwrite
  existing new tasks, modify the old data, or import personal data into tests.
- No package installs, VPN enrollment, privileged service changes or input-device
  permission changes at shell startup. Keep dependency setup explicit.
- Dependency presence is not proof of functioning hardware or enrolled services.
  Report unavailable backends; do not claim every physical action was tested.

## Checks

```sh
python3 tests/verify-source.py
python3 tests/test-profile.py
python3 tests/test-installer.py
python3 tests/test-colors.py  # exact private generator venv required; otherwise skips
bash tests/wrapper-smoke.sh "$PWD"  # Omarchy host, isolated fake runtime child
bash tests/isolated-smoke.sh "$PWD" # actual Wayland, private D-Bus/profile
bash tests/components-smoke.sh "$PWD" # passive tile/dialog creation, no actions
git diff --check
```

Keep native smoke tests isolated. Do not test power, network, VPN, or keyboard
actions on a production session just to satisfy a test count. The test harnesses
must stop only their own processes and leave normal notifications untouched.
Preserve vendored byte identity (including upstream whitespace and line endings).

See `docs/VERIFICATION.md` for observed results and explicit coverage limits.

## Independent elements and verified updates

Only instantiate elements selected in the host shell config. MPRIS-only and
Workspaces-only must not claim Notifications, instantiate SidebarRight, or start
night light. Standalone-smoke tests this with a private bus, both empty and with
an existing notification owner. Never conflate bundled source with active UI.

`bin/manage` is the shared installer/update lifecycle. Rescan alone can leave old
QML handlers active. Every successful install/update must prove a changed host
PID and child source-build identity, plus the selected feature set. Do not restart
in a watched QML service's onCompleted handler (restart loop). Keep existing
profile/venv/font paths stable. Remove only the requested element; retain runtime
and other elements. Do not reactivate an old runtime-owning generation on removal.

Keep runtime.lock in the Python supervisor with close_fds=True; never pass flock
into Quickshell. Engine helpers such as nmcli monitor may survive engine exit.
Run tests/test-lock-lifecycle.py before changing process ownership.

## Agent attribution

Credit work performed by OpenAI Codex with the commit trailer
`Co-authored-by: Codex <codex@openai.com>`. Do not attribute Codex work to Claude.
Preserve genuine author/co-author credits in inherited history; do not rewrite
previous contributors' work to change the GitHub contributors display.

Workspace orientation changes must recreate the original renderer: Qt Grid can
retain old axis metrics despite updated child implicit sizes. Keep an 18px slot
pitch independent of transient surface width; reserve host length on the proper
axis. Run tests/workspace-orientation-smoke.py for repeated top/side round trips.

Clock uses original horizontal/vertical components and popup. Preserve optional nativeSlot defaults in StyledPopup so non-clock popups remain unchanged. Test clock-only isolation, custom formats, orientation round trips and popup edges before deployment.
