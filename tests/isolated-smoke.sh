#!/usr/bin/env bash
# Native Wayland smoke test on a private notification bus and private ii profile.
# Usage: bash tests/isolated-smoke.sh [PLUGIN_CHECKOUT]
# Requires an active Omarchy/Hyprland session. Does not install/enable the plugin.
set -euo pipefail
export II_NATIVE_FEATURES=${II_NATIVE_FEATURES-control-center,mpris,workspaces}
checkout=$(realpath "${1:-$(dirname "$0")/..}")
[[ -f "$checkout/bin/ii-control-center" ]]
testroot=$(mktemp -d /tmp/ii-native-smoke.XXXXXXXX)
export II_TEST_CHECKOUT="$checkout" II_TEST_ROOT="$testroot"
export II_NATIVE_HOME="$testroot/profile"
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
export WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-wayland-1}
export HYPRLAND_INSTANCE_SIGNATURE=${HYPRLAND_INSTANCE_SIGNATURE:-$(hyprctl instances -j | jq -r '.[0].instance')}
export LANG=C.UTF-8
printf 'Isolated smoke artifacts: %s\n' "$testroot"
dbus-run-session -- bash <<'TEST'
set -euo pipefail
launcher="$II_TEST_CHECKOUT/bin/ii-control-center"
python3 "$launcher" serve > "$II_TEST_ROOT/quickshell.log" 2>&1 &
serve_pid=$!
cleanup() {
  python3 "$launcher" stop >/dev/null 2>&1 || true
  # Restrict fallback shutdown to the process we started and its direct children.
  pkill -TERM -P "$serve_pid" 2>/dev/null || true
  kill "$serve_pid" 2>/dev/null || true
  wait "$serve_pid" 2>/dev/null || true
}
trap cleanup EXIT
ready=0
for attempt in {1..100}; do
  kill -0 "$serve_pid" || { cat "$II_TEST_ROOT/quickshell.log"; exit 1; }
  if gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.freedesktop.Notifications.GetServerInformation > "$II_TEST_ROOT/notification-server.txt" 2>/dev/null; then
    ready=1
    break
  fi
  sleep 0.2
done
[[ "$ready" = 1 ]] || { cat "$II_TEST_ROOT/quickshell.log"; exit 1; }
python3 "$launcher" status > "$II_TEST_ROOT/status-before.txt"
jq -e '.ready == true' "$II_TEST_ROOT/status-before.txt"
runtime=$(jq -r '.runtime' "$II_TEST_ROOT/status-before.txt")
runtime_log=$(jq -r '.log' "$II_TEST_ROOT/status-before.txt")
[[ $(qs --no-color ipc -p "$runtime" call nativeControlCenter isOpen) == false ]]
python3 "$launcher" open
sleep 2
python3 "$launcher" status > "$II_TEST_ROOT/status-open.txt"
[[ $(qs --no-color ipc -p "$runtime" call nativeControlCenter isOpen) == true ]]
if command -v grim >/dev/null; then
  # A powered-off output may never produce a frame; do not hang the test.
  timeout 4s grim "$II_TEST_ROOT/panel.png" || printf 'Screenshot unavailable (grim timed out or failed).\n'
fi
python3 "$launcher" close
python3 "$launcher" status > "$II_TEST_ROOT/status-closed.txt"
[[ $(qs --no-color ipc -p "$runtime" call nativeControlCenter isOpen) == false ]]
notify-send --app-name=IIPluginSmoke --expire-time=0 'II upstream integration test' 'Isolated bus; normal notifications are untouched.'
sleep 1
notification_verified=0
while IFS= read -r notification_file; do
  if jq -e 'any(.[]; .appName == "IIPluginSmoke" and .summary == "II upstream integration test")' "$notification_file"; then
    notification_verified=1
    break
  fi
done < <(find "$II_NATIVE_HOME" -path '*/notifications/notifications.json' -type f)
[[ "$notification_verified" = 1 ]]
kill -0 "$serve_pid"
if rg -n 'Failed to load configuration|Type .* unavailable|is not a type|module .* is not installed|Cannot assign to non-existent property|ReferenceError:|TypeError:|Error loading QML' "$II_TEST_ROOT/quickshell.log" "$runtime_log"; then
  exit 1
fi
python3 "$launcher" stop
wait "$serve_pid"
cp -a "$II_TEST_CHECKOUT/vendor/ii" "$II_TEST_ROOT/todo-runtime"
cp "$II_TEST_CHECKOUT/tests/todo-probe.qml" "$II_TEST_ROOT/todo-runtime/shell.qml"
export XDG_CONFIG_HOME="$II_NATIVE_HOME/config"
export XDG_STATE_HOME="$II_NATIVE_HOME/state"
export XDG_CACHE_HOME="$II_NATIVE_HOME/cache"
timeout 8s qs --no-color -p "$II_TEST_ROOT/todo-runtime" > "$II_TEST_ROOT/todo-crud.log" 2>&1
rg -q 'TODO_PROBE_CRUD_PASS' "$II_TEST_ROOT/todo-crud.log"
II_TODO_PROBE_READ_ONLY=1 timeout 8s qs --no-color -p "$II_TEST_ROOT/todo-runtime" > "$II_TEST_ROOT/todo-restart.log" 2>&1
rg -q 'TODO_PROBE_RESTART_PASS' "$II_TEST_ROOT/todo-restart.log"
jq -e 'length == 1 and .[0].content == "IIPluginTodoSmoke" and .[0].done == false' "$XDG_STATE_HOME/quickshell/user/todo.json"
printf 'PASS: native panel open/close, notification persistence, Todo CRUD, reload, and process-restart persistence.\n'
TEST
