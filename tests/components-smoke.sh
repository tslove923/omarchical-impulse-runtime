#!/usr/bin/env bash
# Passive construction/binding test; no tile mainAction or device actions invoked.
set -euo pipefail
export II_NATIVE_FEATURES=${II_NATIVE_FEATURES-control-center,mpris,workspaces}
checkout=$(realpath "${1:-$(dirname "$0")/..}")
testroot=$(mktemp -d /tmp/ii-components-smoke.XXXXXXXX)
export II_NATIVE_HOME="$testroot/profile" II_COMPONENT_ROOT="$testroot"
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
export WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-wayland-1}
export HYPRLAND_INSTANCE_SIGNATURE=${HYPRLAND_INSTANCE_SIGNATURE:-$(hyprctl instances -j | jq -r '.[0].instance')}
export LANG=en_US.UTF-8
python3 "$checkout/bin/ii-control-center" prepare
cp -a "$checkout/vendor/ii" "$testroot/runtime"
cp "$checkout/tests/components-probe.qml" "$testroot/runtime/shell.qml"
mkdir -p "$testroot/stubs"
cat > "$testroot/stubs/warp-cli" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$II_COMPONENT_ROOT/warp-calls.txt"
if [[ "$*" = status ]]; then printf 'Status update: Disconnected\n'; exit 0; fi
printf 'Unexpected WARP action blocked\n' >&2
exit 90
STUB
cat > "$testroot/stubs/hyprctl" <<'STUB'
#!/usr/bin/env bash
if [[ "$*" = 'hyprsunset temperature' ]]; then printf '6500\n'; exit 0; fi
if [[ "$*" = 'hyprsunset gamma' ]]; then printf '100\n'; exit 0; fi
case "$1" in getoption|monitors|activewindow|layers|instances|version|devices) exec /usr/bin/hyprctl "$@";; esac
printf '%s\n' "$*" >> "$II_COMPONENT_ROOT/blocked-hyprctl.txt"
exit 90
STUB
cat > "$testroot/stubs/hyprsunset" <<'STUB'
#!/usr/bin/env bash
# An initialization binding may call startHyprsunset; never start a daemon.
printf '%s\n' "$*" >> "$II_COMPONENT_ROOT/blocked-hyprsunset.txt"
exit 0
STUB
chmod +x "$testroot/stubs/warp-cli" "$testroot/stubs/hyprctl" "$testroot/stubs/hyprsunset"
export PATH="$testroot/stubs:$PATH"
export XDG_CONFIG_HOME="$II_NATIVE_HOME/config" XDG_STATE_HOME="$II_NATIVE_HOME/state" XDG_CACHE_HOME="$II_NATIVE_HOME/cache"
printf 'Components smoke artifacts: %s\n' "$testroot"
timeout 15s dbus-run-session -- qs --no-color -p "$testroot/runtime" > "$testroot/components.log" 2>&1 || { cat "$testroot/components.log"; exit 1; }
cat "$testroot/components.log"
rg -q 'COMPONENT_PROBE_PASS' "$testroot/components.log"
if rg -n 'COMPONENT_PROBE_FAIL|TypeError:|ReferenceError:|is not a type|Type .* unavailable|Cannot assign to non-existent property|module .* is not installed' "$testroot/components.log"; then exit 1; fi
if [[ -f "$testroot/warp-calls.txt" ]] && rg -v '^status$' "$testroot/warp-calls.txt"; then exit 1; fi
printf 'PASS: passive construction of all 17 models/tiles and 5 dialogs; native calendar/todos.\n'
