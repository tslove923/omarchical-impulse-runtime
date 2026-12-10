#!/usr/bin/env bash
# Exercise actual Omarchy qs.Ui resolution and the real plugin wrappers without
# enabling a plugin, starting its real launcher, or touching desktop settings.
# Usage: bash tests/wrapper-smoke.sh [PLUGIN_CHECKOUT] [OMARCHY_SHELL_ROOT]
set -euo pipefail
checkout=$(realpath "${1:-$(dirname "$0")/..}")
hostroot=$(realpath "${2:-/usr/share/omarchy/shell}")
qs_bin=$(command -v qs || command -v quickshell)
for folder in Ui Commons services; do [[ -d "$hostroot/$folder" ]]; done
[[ -f "$checkout/ui/Bar.qml" && -f "$checkout/ui/Runtime.qml" ]]
command -v dbus-run-session >/dev/null
command -v python3 >/dev/null
command -v rg >/dev/null
omarchy plugin validate "$checkout"
if [[ -x /usr/lib/qt6/bin/qmlformat ]]; then
    /usr/lib/qt6/bin/qmlformat --ignore-settings "$checkout/ui/Bar.qml" >/dev/null
    /usr/lib/qt6/bin/qmlformat --ignore-settings "$checkout/ui/Runtime.qml" >/dev/null
fi
testroot=$(mktemp -d /tmp/ii-wrapper-smoke.XXXXXXXX)
printf 'Wrapper smoke artifacts: %s\n' "$testroot"
for folder in Ui Commons services; do cp -a "$hostroot/$folder" "$testroot/$folder"; done
mkdir -p "$testroot/fake-bin" "$testroot/config" "$testroot/state" "$testroot/cache"
cat > "$testroot/fake-bin/python3" <<'FAKE'
#!/usr/bin/env sh
printf '%s\n' "$*" > "$II_WRAPPER_TEST_ROOT/launch-observed.txt"
# Controlled failure tests the real Runtime.qml Process.onExited signature.
exit 7
FAKE
chmod +x "$testroot/fake-bin/python3"
python3 - "$testroot" "$checkout" <<'PY'
import json
from pathlib import Path
import sys
root, checkout = map(Path, sys.argv[1:])
source = '''import QtQuick
import Quickshell
import qs.Ui
ShellRoot {
    id: root
    property var instances: []
    Component.onCompleted: {
        const base = @@UI_BASE@@;
        for (const name of ["Bar.qml", "Runtime.qml"]) {
            const component = Qt.createComponent(base + name);
            if (component.status !== Component.Ready) {
                console.error("WRAPPER_COMPILE_FAIL " + name + " " + component.errorString());
                Qt.quit(); return;
            }
            const instance = component.createObject(null);
            if (!instance) {
                console.error("WRAPPER_CREATE_FAIL " + name + " " + component.errorString());
                Qt.quit(); return;
            }
            root.instances.push(instance);
            console.log("WRAPPER_CREATE_OK " + name);
        }
    }
    Timer {
        interval: 1000
        running: true
        onTriggered: {
            if (root.instances.length === 2)
                console.log("WRAPPER_PROCESS_FAILURE_COUNT " + root.instances[1].failures);
            Qt.quit();
        }
    }
}
'''
(root / 'shell.qml').write_text(source.replace('@@UI_BASE@@', json.dumps(checkout.as_uri() + '/ui/')))
PY
# The fake python3 is visible only to this harness and its Process children.
# No real ii runtime can be launched, regardless of desktop notification state.
if ! dbus-run-session -- env -u HYPRLAND_INSTANCE_SIGNATURE \
    LANG=C.UTF-8 QT_QPA_PLATFORM=offscreen \
    XDG_CONFIG_HOME="$testroot/config" XDG_STATE_HOME="$testroot/state" XDG_CACHE_HOME="$testroot/cache" \
    II_WRAPPER_TEST_ROOT="$testroot" PATH="$testroot/fake-bin:$PATH" \
    timeout 10s "$qs_bin" --no-color -p "$testroot" > "$testroot/wrappers.log" 2>&1; then
    cat "$testroot/wrappers.log"
    exit 1
fi
rg -q 'WRAPPER_CREATE_OK Bar.qml' "$testroot/wrappers.log"
rg -q 'WRAPPER_CREATE_OK Runtime.qml' "$testroot/wrappers.log"
rg -q 'WRAPPER_PROCESS_FAILURE_COUNT 1' "$testroot/wrappers.log"
[[ $(cat "$testroot/launch-observed.txt") == "$checkout/bin/ii-control-center serve" ]]
if rg -n 'WRAPPER_(COMPILE|CREATE)_FAIL|Failed to load configuration|Type .* unavailable|is not a type|Cannot assign to non-existent property|ReferenceError:|TypeError:|Error loading QML' "$testroot/wrappers.log"; then
    exit 1
fi
printf '%s\n' 'PASS: actual host qs.Ui creates Bar/Runtime, correct child launch, and controlled Process failure/retry signal handling.'
