// Exercise the actual Network.qml JavaScript without NetworkManager/device changes.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../vendor/ii/services/Network.qml'), 'utf8');
const context = vm.createContext({});
function run(code) { return vm.runInContext('{\n' + code + '\n}', context); }
function body(start, end) {
    const offset = source.indexOf(start);
    assert.ok(offset >= 0, start);
    const finish = source.indexOf(end, offset + start.length);
    assert.ok(finish >= 0, end);
    return source.slice(offset + start.length, finish);
}
const proc = id => source.split(`        id: ${id}\n`)[1].split('\n    Process {')[0];
context.root = {wifiConnectionError: '', wifiConnectTarget: null, wifiNetworks: [], updates: 0,
    update() { this.updates++; }};
context.connectProc = {running: false, exec(command) { this.command = command; }};
vm.runInContext('function connectToWifiNetwork(accessPoint, password = "") {' + body(
    '    function connectToWifiNetwork(accessPoint: WifiAccessPoint, password = ""): void {',
    '\n    }\n\n    function disconnectWifiNetwork') + '}', context);
vm.runInContext('function changePassword(network, password, username = "") {' + body(
    '    function changePassword(network: WifiAccessPoint, password: string, username = ""): void {',
    '\n    }\n\n    Process {') + '}', context);
context.ap = {ssid: 'Cafe: "test" $(untouched)', bssid: '00:11:22:33:44:55', askingPassword: true};
run('connectToWifiNetwork(ap)');
assert.equal(context.root.wifiConnectTarget, context.ap);
assert.equal(context.connectProc.command.at(-3), context.ap.ssid);
assert.equal(context.connectProc.command.includes('--ask'), false);
const exited = proc('connectProc').split('onExited: (exitCode, exitStatus) => {')[1].split('\n        }\n    }')[0];
context.failure = 'Error: Secrets were required, but not provided.';
context.exitCode = 4;
run(exited);
assert.equal(context.ap.askingPassword, true);
assert.equal(context.root.wifiConnectTarget, null);
context.secret = 'a "test" $password `untouched`';
run('changePassword(ap, secret)');
assert.equal(context.root.wifiConnectTarget, context.ap); // The old retry lost this.
assert.equal(context.connectProc.command.includes('--ask'), true);
assert.equal(context.connectProc.command.includes(context.secret), false);
assert.equal(context.connectProc.pendingPassword, context.secret);
assert.equal(context.connectProc.command.includes('modify'), false); // Works without a saved profile.
context.running = true;
context.pendingPassword = context.connectProc.pendingPassword;
context.write = value => context.written = value;
context.stdinEnabled = true;
run(proc('connectProc').split('onRunningChanged: {')[1].split('\n        }\n        // Consume')[0]);
assert.equal(context.written, context.secret + '\n');
assert.equal(context.pendingPassword, '');
assert.equal(context.stdinEnabled, false);
context.exitCode = 0;
run(exited);
assert.equal(context.ap.askingPassword, false);
assert.equal(context.root.wifiConnectTarget, null);
run('changePassword(ap, "")');
assert.match(context.root.wifiConnectionError, /non-empty/);
run('changePassword(ap, "bad\\npassword")');
assert.equal(context.root.wifiConnectTarget, null);
context.connectProc.running = true;
run('connectToWifiNetwork(ap)');
assert.equal(context.root.wifiConnectTarget, null); // Concurrent submissions cannot replace target.
context.root.wifiConnectTarget = null;
context.exitCode = 4;
context.failure = 'Not authorized to control networking';
run(exited); // No null dereference; authorization failures are not password prompts.
assert.equal(context.ap.askingPassword, false);
assert.match(context.root.wifiConnectionError, /permissions/);
const networkHandler = proc('getNetworks').split('            onStreamFinished: {')[1].split('\n            }\n        }')[0];
context.apComp = {createObject(parent, props) {
    return {lastIpcObject: props.lastIpcObject, askingPassword: false, destroyed: false,
        get ssid() { return this.lastIpcObject.ssid; },
        get frequency() { return this.lastIpcObject.frequency; },
        get bssid() { return this.lastIpcObject.bssid; },
        destroy() { this.destroyed = true; }};
}};
const row = (active, name) => `${active}:75:2412:${name}:00\\:11\\:22\\:33\\:44\\:55:WPA2`;
context.text = row('yes', 'Old');
run(networkHandler);
const old = context.root.wifiNetworks[0];
context.text = row('yes', 'New\\:cafe');
run(networkHandler);
assert.equal(old.destroyed, true);
assert.equal(context.root.wifiNetworks.length, 1);
assert.equal(context.root.wifiNetworks[0].ssid, 'New:cafe');
assert.equal(context.root.wifiNetworks[0].lastIpcObject.active, true);
context.root.wifiConnectTarget = context.root.wifiNetworks[0];
context.text = '';
run(networkHandler);
assert.equal(context.root.wifiConnectTarget.destroyed, false);
assert.equal(context.root.wifiConnectTarget.lastIpcObject.active, false);
context.root.wifiConnectTarget = null;
run(networkHandler);
assert.equal(context.root.wifiNetworks.length, 0);
const nameHandler = proc('updateNetworkName').split('onStreamFinished: {')[1].split('\n            }\n        }')[0];
context.text = 'loopback:connected (externally):lo\nwifi:connected:New cafe\n'; run(nameHandler);
assert.equal(context.root.networkName, 'New cafe');
context.text = 'loopback:connected (externally):lo\nwireguard:connected:wg0\nwifi:disconnected:--\n'; run(nameHandler);
assert.equal(context.root.networkName, '');
context.text = 'wifi:connected:New:cafe\n'; run(nameHandler);
assert.equal(context.root.networkName, 'New:cafe'); // Disconnect used to retain last SSID.
context.text = ''; run(proc('updateNetworkStrength').match(/onStreamFinished: (.*)/)[1]);
assert.equal(context.root.networkStrength, 0);
for (const id of ['getNetworks', 'wifiStatusProcess', 'updateNetworkName', 'updateNetworkStrength']) context[id] = {};
context.updateConnectionType = {startCheck() { this.checked = true; }};
run(body('    function update() {', '\n    }'));
assert.equal(context.getNetworks.running, true);
assert.equal(context.updateConnectionType.checked, true);
console.log('PASS: new-network password/retry, stdin-only secrets, concurrent attempts, error handling, SSID changes, disconnect clearing, refresh wiring. No real network actions.');
