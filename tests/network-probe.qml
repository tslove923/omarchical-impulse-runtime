import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

ShellRoot {
    id: root
    property int phase: 0
    property int ticks: 0
    function check(condition, message) {
        if (!condition) {
            console.error("NETWORK_PROBE_FAIL: " + message);
            Qt.exit(1);
        }
    }
    Process { id: disconnectFake; command: ["nmcli", "test-disconnect"] }
    Timer {
        interval: 100
        running: true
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
                root.phase = 3;
            } else if (root.phase === 3 && Network.networkName === "" && Network.active === null && Network.networkStrength === 0 && Network.wifiStatus === "disconnected") {
                Network.rescanWifi();
                root.phase = 4;
            } else if (root.phase === 4 && !Network.wifiScanning) {
                console.log("NETWORK_PROBE_PASS: new-network stdin password, retry, live SSID/list refresh, missed-event polling, disconnect clearing, scan completion");
                Qt.quit();
            }
        }
    }
}
