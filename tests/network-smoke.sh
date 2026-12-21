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
printf 'singleton GlobalStates 1.0 GlobalStates.qml\n' > "$testroot/runtime/qmldir"
cat > "$testroot/runtime/GlobalStates.qml" <<'QML'
pragma Singleton
import Quickshell
Singleton { property bool sidebarRightOpen: false }
QML
cp "$checkout/tests/network-probe.qml" "$testroot/runtime/shell.qml"
cat > "$testroot/stubs/nmcli" <<'PY'
#!/usr/bin/env python3
import os, pathlib, signal, sys
base = pathlib.Path(os.environ['II_NETWORK_TEST_ROOT'])
statefile = base / 'state'
state = statefile.read_text().strip() if statefile.exists() else 'Old'
args = sys.argv[1:]
if args == ['monitor']:
    signal.signal(signal.SIGUSR1, lambda *_: print('test device changed', flush=True))
    (base / 'monitor.pid').write_text(str(os.getpid()))
    while True:
        signal.pause()
if args == ['test-disconnect']:
    statefile.write_text('')
    sys.exit(0)
if args == ['test-event']:
    os.kill(int((base / 'monitor.pid').read_text()), signal.SIGUSR1)
    sys.exit(0)
if args == ['test-reconnect']:
    statefile.write_text('Old')
    sys.exit(0)
if args == ['dev', 'wifi', 'list', '--rescan', 'yes']:
    with (base / 'scans').open('a') as log:
        log.write('manual scan\n')
    sys.exit(0)
if 'list' in args:
    assert args[-2:] == ['--rescan', 'no'], args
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
export II_NATIVE_NMCLI_MONITOR="$checkout/bin/nmcli-monitor"
export XDG_CONFIG_HOME="$testroot/config" XDG_STATE_HOME="$testroot/state-home" XDG_CACHE_HOME="$testroot/cache"
export QT_QPA_PLATFORM=offscreen
export XDG_RUNTIME_DIR="$testroot/xdg-runtime"
mkdir -m 700 "$XDG_RUNTIME_DIR"
unset WAYLAND_DISPLAY
# No service directories: this probe does not need host portal activation.
cat > "$testroot/bus.conf" <<'DBUS'
<busconfig>
    <type>session</type>
    <listen>unix:tmpdir=/tmp</listen>
    <auth>EXTERNAL</auth>
    <policy context="default">
        <allow send_destination="*"/>
        <allow receive_sender="*"/>
    </policy>
</busconfig>
DBUS
printf 'Network smoke artifacts: %s\n' "$testroot"
timeout 25s dbus-run-session --config-file="$testroot/bus.conf" -- qs --no-color -p "$testroot/runtime" > "$testroot/network.log" 2>&1 || { cat "$testroot/network.log"; exit 1; }
cat "$testroot/network.log"
rg -q 'NETWORK_PROBE_PASS' "$testroot/network.log"
if rg -n 'NETWORK_PROBE_FAIL|TypeError:|ReferenceError:|Cannot assign|not a type|Error:' "$testroot/network.log"; then exit 1; fi

[[ $(cat "$testroot/scans") == 'manual scan' ]]
check_monitor_exit() {
    local pid
    pid=$(cat "$testroot/monitor.pid")
    for _ in {1..50}; do
        if [[ ! -e "/proc/$pid/stat" ]] || grep -q ') Z ' "/proc/$pid/stat" 2>/dev/null; then
            return 0
        fi
        sleep 0.1
    done
    printf 'Fake monitor %s survived shell exit\n' "$pid" >&2
    return 1
}
check_monitor_exit
rm "$testroot/monitor.pid"
# A hard exit cannot run a QML destruction handler.
II_NETWORK_LIFETIME_ONLY=1 timeout 15s dbus-run-session --config-file="$testroot/bus.conf" -- bash -eu <<'CRASH'
    qs --no-color -p "$II_NETWORK_TEST_ROOT/runtime" > "$II_NETWORK_TEST_ROOT/crash.log" 2>&1 &
    qs_pid=$!
    trap 'kill "$qs_pid" 2>/dev/null || true' EXIT
    for _ in {1..50}; do
        [[ ! -s "$II_NETWORK_TEST_ROOT/monitor.pid" ]] || break
        sleep 0.1
    done
    [[ -s "$II_NETWORK_TEST_ROOT/monitor.pid" ]] || { cat "$II_NETWORK_TEST_ROOT/crash.log"; exit 1; }
    kill -KILL "$qs_pid"
    wait "$qs_pid" 2>/dev/null || [[ $? == 137 ]]
    trap - EXIT
CRASH
check_monitor_exit
printf 'PASS: fake nmcli monitor stopped after normal and forced shell exit.\n'
