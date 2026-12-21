import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services

ShellRoot {
    id: root
    property int phase: 0
    property int ticks: 0
    property int phaseStart: 0
    // Instantiate the service without performing any actions in the crash case.
    readonly property string monitoredName: Network.networkName
    function check(condition, message) {
        if (!condition) {
            console.error("NETWORK_PROBE_FAIL: " + message);
            Qt.exit(1);
        }
    }
    Process { id: disconnectFake; command: ["nmcli", "test-disconnect"] }
    Process { id: eventFake; command: ["nmcli", "test-event"] }
    Process { id: reconnectFake; command: ["nmcli", "test-reconnect"] }
    Timer {
        interval: 100
        running: Quickshell.env("II_NETWORK_LIFETIME_ONLY") !== "1"
        repeat: true
        onTriggered: {
            root.ticks++;
            if (root.ticks > 210) {
                root.check(false, "timeout in phase " + root.phase);
                return;
            }
            const target = Network.wifiNetworks.find(n => n.ssid === "New:cafe");
            if (root.phase === 0 && target && Network.networkName === "Old") {
                Network.connectToWifiNetwork(target);
                root.phase = 1;
            } else if (root.phase === 1 && target?.askingPassword && !Network.wifiConnecting) {
                root.check(Network.wifiConnectTarget === null, "failed target cleared");
                Network.changePassword(target, "fake test password");
                root.check(Network.wifiConnectTarget === target, "retry target retained");
                root.phase = 2;
            } else if (root.phase === 2 && !Network.wifiConnecting && Network.networkName === "New:cafe" && Network.active?.ssid === "New:cafe") {
                root.check(!target.askingPassword, "password prompt closed on success");
                root.check(!Network.ethernet, "disconnected Ethernet is not connected");
                disconnectFake.running = true;
                root.phaseStart = root.ticks;
                root.phase = 3;
            } else if (root.phase === 3 && root.ticks > root.phaseStart + 55) {
                root.check(Network.networkName === "New:cafe", "no silent polling while closed");
                eventFake.running = true;
                root.phase = 4;
            } else if (root.phase === 4 && Network.networkName === "" && Network.active === null && Network.networkStrength === 0 && Network.wifiStatus === "disconnected") {
                reconnectFake.running = true;
                root.phase = 5;
            } else if (root.phase === 5 && !reconnectFake.running) {
                GlobalStates.sidebarRightOpen = true;
                root.phaseStart = root.ticks;
                root.phase = 6;
            } else if (root.phase === 6 && Network.networkName === "Old") {
                root.check(root.ticks < root.phaseStart + 20, "refresh immediately on open");
                disconnectFake.running = true;
                root.phase = 7;
            } else if (root.phase === 7 && Network.networkName === "") {
                Network.rescanWifi();
                root.phase = 8;
            } else if (root.phase === 8 && !Network.wifiScanning) {
                console.log("NETWORK_PROBE_PASS: password stdin and retry, no closed polling, monitor events while closed, refresh on open, missed-event polling while open, explicit scan");
                Qt.quit();
            }
        }
    }
}
