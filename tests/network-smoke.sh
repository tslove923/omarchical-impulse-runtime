#!/usr/bin/env bash
# Actual QML service + fake nmcli; never touches production networking.
set -euo pipefail
export II_NATIVE_FEATURES=${II_NATIVE_FEATURES-control-center,mpris,workspaces}
checkout=$(realpath "${1:-$(dirname "$0")/..}")
testroot=$(mktemp -d /tmp/ii-network-smoke.XXXXXXXX)
mkdir -p "$testroot/runtime/services/network" "$testroot/stubs"
cp "$checkout/vendor/ii/services/Network.qml" "$testroot/runtime/services/"
cp "$checkout/vendor/ii/services/network/WifiAccessPoint.qml" "$testroot/runtime/services/network/"
printf 'singleton Network 1.0 Network.qml\n' > "$testroot/runtime/services/qmldir"
cp "$checkout/tests/network-probe.qml" "$testroot/runtime/shell.qml"
cat > "$testroot/stubs/nmcli" <<'PY'
#!/usr/bin/env python3
import os, pathlib, sys
base = pathlib.Path(os.environ['II_NETWORK_TEST_ROOT'])
statefile = base / 'state'
state = statefile.read_text().strip() if statefile.exists() else 'Old'
args = sys.argv[1:]
if args == ['monitor']:
    # No events: the periodic reconciliation must still detect changes.
    sys.exit(0)
if args == ['test-disconnect']:
    statefile.write_text('')
    sys.exit(0)
if 'connect' in args:
    if '--ask' not in args:
        print('Error: Secrets were required, but not provided.', file=sys.stderr)
        sys.exit(4)
    # The secret must be on stdin, never in argv or environment.
    assert 'fake test password' not in args
    assert sys.stdin.readline().rstrip('\n') == 'fake test password'
    assert sys.stdin.read() == ''
    statefile.write_text('New:cafe')
    sys.exit(0)
if args == ['radio', 'wifi']:
    print('enabled')
elif 'TYPE,STATE' in args:
    print('ethernet:disconnected')
    print('wifi:' + ('connected' if state else 'disconnected'))
elif 'CONNECTIVITY' in args:
    print('full' if state else 'none')
elif 'TYPE,STATE,CONNECTION' in args:
    print('loopback:connected (externally):lo')
    print('wifi:' + ('connected:' + state if state else 'disconnected:--'))
elif 'IN-USE,SIGNAL,SSID' in args:
    print('IN-USE SIGNAL SSID')
    if state: print('* 80 ' + state)
elif 'ACTIVE,SIGNAL,FREQ,SSID,BSSID,SECURITY' in args:
    for name in ['Old', 'New:cafe']:
        print(('yes' if state == name else 'no') + ':80:2412:' + name.replace(':', '\\:') + ':00\\:11\\:22\\:33\\:44\\:55:WPA2')
else:
    print('Unexpected fake nmcli command', file=sys.stderr)
    sys.exit(90)
PY
chmod +x "$testroot/stubs/nmcli"
export II_NETWORK_TEST_ROOT="$testroot" PATH="$testroot/stubs:$PATH"
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
export WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-wayland-1}
printf 'Network smoke artifacts: %s\n' "$testroot"
timeout 25s dbus-run-session -- qs --no-color -p "$testroot/runtime" > "$testroot/network.log" 2>&1 || { cat "$testroot/network.log"; exit 1; }
cat "$testroot/network.log"
rg -q 'NETWORK_PROBE_PASS' "$testroot/network.log"
if rg -n 'NETWORK_PROBE_FAIL|TypeError:|ReferenceError:|Cannot assign|not a type|Error:' "$testroot/network.log"; then exit 1; fi
