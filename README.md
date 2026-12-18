# Omarchical Impulse — Runtime

The shared, headless Illogical Impulse runtime for Omarchy.

Plugin ID: `omarchical-impulse.runtime`.

## How it works

One separate Quickshell process preserves upstream ii's own QML namespace and
private profile. It starts only the elements enabled in Omarchy's configuration:

| Element | What starts |
| --- | --- |
| [Control Center](https://github.com/tslove923/omarchy-ii-control-center) | Sidebar, notifications, and associated dialogs |
| [MPRIS](https://github.com/tslove923/omarchy-ii-mpris-indicator) | Original media indicator and player popup |
| [Clock](https://github.com/tslove923/omarchy-ii-clock) | Original horizontal/vertical clock and date/uptime/tasks popup |
| [Workspaces](https://github.com/tslove923/omarchy-ii-workspaces) | Original workspace indicator and monitor-local model |

Install any one element or combine them. **Control Center is not required for
MPRIS, Workspaces or Clock.** Without Control Center, the runtime does not start its
notification server, quick-settings panel, night-light service, or Control Center dialogs. Your
existing notification daemon remains in charge. No second desktop or full bar
is started. The source bundle includes all original components, but only selected
components are instantiated.

## Install

On an active Omarchy/Hyprland desktop, as your normal user:

```sh
git clone https://github.com/tslove923/omarchical-impulse-runtime.git
cd omarchical-impulse-runtime
./bin/install --packages
```

Omit `--packages` when dependencies are already available. This creates the
service entry, preserves a config backup, restarts Omarchy, and checks the new
engine's PID and runtime's source-build identity. Then run an element's
`bin/install` to add it in its existing or default bar position. Only Control
Center installation changes notification ownership; it refuses unrelated daemons.

## Updating and removing

After pulling changes in the runtime or an element, run that checkout's
`./bin/install` again. Installation is also the update command: it always
restarts the host and child, then verifies the running runtime against the
installed source. `rescanPlugins` alone is **not** a reliable QML code update.
A failed restart/build check is reported as failure, not a successful update.

Element `./bin/uninstall` removes only that element and retains the shared
runtime and other widgets. Runtime `./bin/uninstall` refuses while elements
still depend on it. Rollback records and backups live outside the plugin tree
under `~/.local/state/omarchical-impulse.installations/`. Newer unrelated settings
are preserved. Original widget records are retained in the backup; removal does not reactivate
an old runtime-owning generation.

The stable private profile remains `~/.local/state/omarchy/ii-native/` so settings,
to-dos, clocks, and history survive the split. `II_NATIVE_HOME` selects an isolated
profile. Moving the runtime preserves user data and only repoints a verified old
Control Center runtime link. No personal data belongs in the source repository.

```sh
./bin/ii-control-center status
python3 tests/verify-source.py
python3 tests/test-profile.py
python3 tests/test-installer.py
bash tests/standalone-smoke.sh "$PWD"
```

`II_NATIVE_FEATURES=mpris` (or `workspaces`, or a comma-separated list) selects
components for isolated tests; normal installation reads Omarchy's enabled widget
IDs. `II_NATIVE_RUNTIME` lets element helpers find a nonstandard runtime checkout.

## Source and limitations

The actual upstream shell is vendored from end-4/dots-hyprland with original
licenses and pinned hashes under `provenance/`. Canonical adapters under `native/`
are packaged using `bin/sync-native-modules` and byte-checked by the verifier.
The reduced entrypoint is recorded in `provenance/entrypoint.qml`.

This is development software, with no stable release tag. See
[verification](docs/VERIFICATION.md) for observed coverage and remaining checks.
