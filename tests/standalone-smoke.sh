#!/usr/bin/env bash
# Actual reduced entrypoint, private profile/bus, no media/workspace actions.
set -euo pipefail
export LANG=C.UTF-8
checkout=$(realpath "${1:-$(dirname "$0")/..}")
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
export WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-wayland-1}
export HYPRLAND_INSTANCE_SIGNATURE=${HYPRLAND_INSTANCE_SIGNATURE:-$(hyprctl instances -j | jq -r '.[0].instance')}
export II_TEST_CHECKOUT="$checkout"
for elements in '' clock mpris workspaces clock,mpris,workspaces; do
    for existing_owner in no yes; do
        export II_NATIVE_FEATURES="$elements"
        export II_EXISTING_OWNER="$existing_owner"
        export II_NATIVE_HOME=$(mktemp -d /tmp/impulse-standalone.XXXXXXXX)
        timeout 25s dbus-run-session -- bash <<'TEST'
set -euo pipefail
launcher="$II_TEST_CHECKOUT/bin/ii-control-center"
owner_pid=''
if [[ "$II_EXISTING_OWNER" == yes ]]; then
    python3 -u -c 'import dbus, time; bus=dbus.SessionBus(); bus.request_name("org.freedesktop.Notifications"); time.sleep(22)' &
    owner_pid=$!
    for n in {1..30}; do
        [[ $(gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus --method org.freedesktop.DBus.NameHasOwner org.freedesktop.Notifications) == '(true,)' ]] && break
        sleep .1
    done
fi
before=$(gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus --method org.freedesktop.DBus.NameHasOwner org.freedesktop.Notifications)
owner_before=$(gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus --method org.freedesktop.DBus.GetNameOwner org.freedesktop.Notifications 2>/dev/null || true)
python3 "$launcher" serve > "$II_NATIVE_HOME/launcher.log" 2>&1 &
child=$!
cleanup() {
    python3 "$launcher" stop >/dev/null 2>&1 || true
    kill "$child" 2>/dev/null || true
    [[ -z "$owner_pid" ]] || kill "$owner_pid" 2>/dev/null || true
    wait "$child" 2>/dev/null || true
}
trap cleanup EXIT
ready=no
for n in {1..60}; do
    kill -0 "$child" || { cat "$II_NATIVE_HOME/launcher.log" "$II_NATIVE_HOME/runtime.log"; exit 1; }
    if python3 "$launcher" status > "$II_NATIVE_HOME/status.json"; then ready=yes; break; fi
    sleep .1
done
[[ "$ready" == yes ]] || { cat "$II_NATIVE_HOME/runtime.log"; exit 1; }
jq -e '.ready and (.build == .expectedBuild)' "$II_NATIVE_HOME/status.json"
[[ $(jq -r '.features | join(",")' "$II_NATIVE_HOME/status.json") == "$II_NATIVE_FEATURES" ]]
runtime="$II_TEST_CHECKOUT/vendor/ii/shell.qml"
for element in clock mpris workspaces; do
    target=nativeMedia; [[ "$element" != clock ]] || target=nativeClock; [[ "$element" != workspaces ]] || target=nativeWorkspaces
    if [[ ",$II_NATIVE_FEATURES," == *",$element,"* ]]; then
        qs --no-color ipc -p "$runtime" call "$target" status | jq -e 'type == "object"'
    else
        [[ $(qs --no-color ipc -p "$runtime" call "$target" status) == "Target not found." ]] || { echo "Unexpected $target"; exit 1; }
    fi
done
[[ $(qs --no-color ipc -p "$runtime" call sidebarRight open) == "Target not found." ]] || { echo "Unexpected Control Center"; exit 1; }
[[ $(gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus --method org.freedesktop.DBus.NameHasOwner org.freedesktop.Notifications) == "$before" ]]
[[ $(gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus --method org.freedesktop.DBus.GetNameOwner org.freedesktop.Notifications 2>/dev/null || true) == "$owner_before" ]]
if rg 'TypeError:|ReferenceError:|is not a type|Type .* unavailable|Cannot assign to non-existent property|module .* is not installed' "$II_NATIVE_HOME/runtime.log"; then exit 1; fi
printf 'PASS standalone %s; pre-existing notification owner: %s; artifacts: %s\n' "$II_NATIVE_FEATURES" "$II_EXISTING_OWNER" "$II_NATIVE_HOME"
TEST
    done
done
