#!/usr/bin/env bash
# Original sidebar + new editor on actual Wayland/private D-Bus and private profile.
set -euo pipefail
export II_NATIVE_FEATURES=${II_NATIVE_FEATURES-control-center,mpris,workspaces}
checkout=$(realpath "${1:-$(dirname "$0")/..}")
probe=$(mktemp -d /tmp/ii-clock-editor-smoke.XXXXXXXX)
cp -a "$checkout/vendor" "$probe/vendor"
cp -a "$checkout/native" "$probe/native"
cp "$checkout/tests/world-clock-editor-probe.qml" "$probe/vendor/ii/shell.qml"
mkdir -p "$probe/profile/config/illogical-impulse" "$probe/profile/state/quickshell/user" "$probe/profile/cache/quickshell/notifications"
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
export WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-wayland-1}
export HYPRLAND_INSTANCE_SIGNATURE=${HYPRLAND_INSTANCE_SIGNATURE:-$(hyprctl instances -j | jq -r '.[0].instance')}
export XDG_CONFIG_HOME="$probe/profile/config" XDG_STATE_HOME="$probe/profile/state" XDG_CACHE_HOME="$probe/profile/cache" LANG=en_US.UTF-8
for phase in seed reload; do
    dbus-run-session -- env II_CLOCK_TEST_PHASE="$phase" timeout 20 qs -p "$probe/vendor/ii" > "$probe/$phase.log" 2>&1
    rg -q "WORLD_CLOCK_EDITOR_PASS $phase" "$probe/$phase.log"
    expected=7
    [[ $phase == reload ]] && expected=6
    jq -e "length == $expected" "$XDG_CONFIG_HOME/illogical-impulse/world-clocks.json" >/dev/null
done
printf 'PASS: original sidebar/editor, add/remove, duplicate/unsafe-zone rejection, and restart persistence. Artifacts: %s\n' "$probe"
