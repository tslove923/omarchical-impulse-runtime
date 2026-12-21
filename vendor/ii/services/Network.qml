pragma Singleton
pragma ComponentBehavior: Bound

// Took many bits from https://github.com/caelestia-dots/shell (GPLv3)

import Quickshell
import Quickshell.Io
import QtQuick
import qs
import qs.services.network

/**
 * Network service with nmcli.
 */
Singleton {
    id: root

    property bool wifi: true
    property bool ethernet: false

    property bool wifiEnabled: false
    property bool wifiScanning: false
    property bool wifiConnecting: connectProc.running
    property string wifiConnectionError: ""
    property WifiAccessPoint wifiConnectTarget
    readonly property list<WifiAccessPoint> wifiNetworks: []
    readonly property WifiAccessPoint active: wifiNetworks.find(n => n.active) ?? null
    readonly property list<var> friendlyWifiNetworks: [...wifiNetworks].sort((a, b) => {
        if (a.active && !b.active)
            return -1;
        if (!a.active && b.active)
            return 1;
        return b.strength - a.strength;
    })
    property string wifiStatus: "disconnected"

    property string networkName: ""
    property int networkStrength
    property string materialSymbol: root.ethernet
        ? "lan"
        : (root.wifiEnabled && root.wifiStatus === "connected")
            ? (
                (root.active?.strength ?? 0) > 83 ? "signal_wifi_4_bar" :
                (root.active?.strength ?? 0) > 67 ? "network_wifi" :
                (root.active?.strength ?? 0) > 50 ? "network_wifi_3_bar" :
                (root.active?.strength ?? 0) > 33 ? "network_wifi_2_bar" :
                (root.active?.strength ?? 0) > 17 ? "network_wifi_1_bar" :
                "signal_wifi_0_bar"
            )
            : (root.wifiStatus === "connecting")
                ? "signal_wifi_statusbar_not_connected"
                : (root.wifiStatus === "disconnected")
                    ? "wifi_find"
                    : (root.wifiStatus === "disabled")
                        ? "signal_wifi_off"
                        : "signal_wifi_bad"

    // Control
    function enableWifi(enabled = true): void {
        const cmd = enabled ? "on" : "off";
        enableWifiProc.exec(["nmcli", "radio", "wifi", cmd]);
    }

    function toggleWifi(): void {
        enableWifi(!wifiEnabled);
    }

    function rescanWifi(): void {
        wifiScanning = true;
        rescanProcess.running = true;
    }

    function connectToWifiNetwork(accessPoint: WifiAccessPoint, password = ""): void {
        if (!accessPoint || connectProc.running) return;
        accessPoint.askingPassword = false;
        root.wifiConnectionError = "";
        root.wifiConnectTarget = accessPoint;
        // --ask reads secrets from stdin, never from shell text or process argv.
        // device wifi connect creates a profile for a new network as well.
        connectProc.pendingPassword = password;
        connectProc.stdinEnabled = password.length > 0;
        const command = ["nmcli", "--wait", "30"];
        if (password.length > 0) command.push("--ask");
        command.push("device", "wifi", "connect", accessPoint.ssid);
        if (accessPoint.bssid) command.push("bssid", accessPoint.bssid);
        connectProc.exec(command);
    }

    function disconnectWifiNetwork(): void {
        if (active) disconnectProc.exec(["nmcli", "connection", "down", active.ssid]);
    }

    function openPublicWifiPortal() {
        Quickshell.execDetached(["xdg-open", "https://nmcheck.gnome.org/"]) // From some StackExchange thread, seems to work
    }

    function changePassword(network: WifiAccessPoint, password: string, username = ""): void {
        // Enterprise network setup still requires the existing Details editor.
        if (!password.length || /[\r\n]/.test(password)) {
            root.wifiConnectionError = "Enter a non-empty, single-line Wi-Fi password.";
            return;
        }
        connectToWifiNetwork(network, password);
    }

    Process {
        id: enableWifiProc
    }

    Process {
        id: connectProc
        property string pendingPassword: ""
        property string failure: ""
        environment: ({ LANG: "C", LC_ALL: "C" })
        onRunningChanged: {
            if (running) {
                failure = "";
                if (pendingPassword.length > 0) {
                    write(pendingPassword + "\n");
                    pendingPassword = "";
                    stdinEnabled = false;
                }
            }
        }
        // Consume output without logging prompts or possible secret echoes.
        stdout: StdioCollector {}
        stderr: StdioCollector {
            onStreamFinished: connectProc.failure = text
        }
        onExited: (exitCode, exitStatus) => {
            const target = root.wifiConnectTarget;
            const needsPassword = /secrets|password|802-11-wireless-security/i.test(failure);
            if (target) target.askingPassword = exitCode !== 0 && needsPassword;
            if (exitCode !== 0) {
                root.wifiConnectionError = needsPassword
                    ? "A Wi-Fi password is required or was rejected. Enter it and try again."
                    : "Could not connect. Check Wi-Fi availability and network permissions, then retry. Enterprise networks need setup in Details.";
            }
            pendingPassword = "";
            root.wifiConnectTarget = null;
            root.update();
        }
    }

    Process {
        id: disconnectProc
        stdout: SplitParser {
            onRead: getNetworks.running = true
        }
    }

    Process {
        id: rescanProcess
        command: ["nmcli", "dev", "wifi", "list", "--rescan", "yes"]
        onExited: {
            root.wifiScanning = false;
            root.update();
        }
    }

    // Status update
    function update() {
        getNetworks.running = true;
        updateConnectionType.startCheck();
        wifiStatusProcess.running = true
        updateNetworkName.running = true;
        updateNetworkStrength.running = true;
    }

    // Refresh on open and reconcile missed events only while the panel is visible.
    Timer {
        interval: 5000
        running: GlobalStates.sidebarRightOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: root.update()
    }

    // Coalesce bursts; the monitor still keeps the closed panel's state current.
    Timer {
        id: monitorUpdate
        interval: 150
        onTriggered: root.update()
    }

    // Retry only the subscription if NetworkManager goes away.
    Timer {
        id: monitorRetry
        interval: 5000
        onTriggered: subscriber.running = true
    }

    Process {
        id: subscriber
        running: true
        command: [Quickshell.env("II_NATIVE_NMCLI_MONITOR") || Quickshell.shellPath("../../bin/nmcli-monitor")]
        onExited: monitorRetry.restart()
        stdout: SplitParser {
            onRead: monitorUpdate.restart()
        }
    }

    Process {
        id: updateConnectionType
        environment: ({ LANG: "C", LC_ALL: "C" })
        property string buffer
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE d status && nmcli -t -f CONNECTIVITY g"]
        running: true
        function startCheck() {
            if (running) return;
            buffer = "";
            updateConnectionType.running = true;
        }
        stdout: SplitParser {
            onRead: data => {
                updateConnectionType.buffer += data + "\n";
            }
        }
        onExited: (exitCode, exitStatus) => {
            const lines = updateConnectionType.buffer.trim().split('\n');
            const connectivity = lines.pop() // none, limited, full
            let hasEthernet = false;
            let hasWifi = false;
            let wifiStatus = "disconnected";
            lines.forEach(line => {
                if (line.startsWith("ethernet:connected"))
                    hasEthernet = true;
                else if (line.includes("wifi:")) {
                    if (line.includes("disconnected")) {
                        wifiStatus = "disconnected"
                    }
                    else if (line.includes("connected")) {
                        hasWifi = true;
                        wifiStatus = "connected"

                        if (connectivity === "limited") {
                            hasWifi = false;
                            wifiStatus = "limited"
                        }
                    }
                    else if (line.includes("connecting")) {
                        wifiStatus = "connecting"
                    }
                    else if (line.includes("unavailable")) {
                        wifiStatus = "disabled"
                    }
                }
            });
            root.wifiStatus = wifiStatus;
            root.ethernet = hasEthernet;
            root.wifi = hasWifi;
        }
    }

    Process {
        id: updateNetworkName
        command: ["nmcli", "--escape", "no", "-t", "-f", "TYPE,STATE,CONNECTION", "device", "status"]
        environment: ({ LANG: "C", LC_ALL: "C" })
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                // Ignore loopback/VPN profiles and preserve colons in names.
                const devices = text.trim().split("\n").map(line => line.split(":"));
                const connected = type => devices.find(d => d[0] === type && d[1].startsWith("connected"));
                const device = connected("wifi") ?? connected("ethernet");
                root.networkName = device ? device.slice(2).join(":") : "";
            }
        }
    }

    Process {
        id: updateNetworkStrength
        running: true
        command: ["sh", "-c", "nmcli -f IN-USE,SIGNAL,SSID device wifi list --rescan no | awk '/^\\*/{if (NR!=1) {print $2}}'"]
        stdout: StdioCollector {
            onStreamFinished: root.networkStrength = parseInt(text.trim()) || 0
        }
    }

    Process {
        id: wifiStatusProcess
        command: ["nmcli", "radio", "wifi"]
        Component.onCompleted: running = true
        environment: ({
            LANG: "C",
            LC_ALL: "C"
        })
        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiEnabled = text.trim() === "enabled";
            }
        }
    }

    Process {
        id: getNetworks
        running: true
        command: ["nmcli", "-g", "ACTIVE,SIGNAL,FREQ,SSID,BSSID,SECURITY", "d", "w", "list", "--rescan", "no"]
        environment: ({
            LANG: "C",
            LC_ALL: "C"
        })
        stdout: StdioCollector {
            onStreamFinished: {
                const PLACEHOLDER = "STRINGWHICHHOPEFULLYWONTBEUSED";
                const rep = new RegExp("\\\\:", "g");
                const rep2 = new RegExp(PLACEHOLDER, "g");

                const allNetworks = text.trim().split("\n").map(n => {
                    const net = n.replace(rep, PLACEHOLDER).split(":");
                    return {
                        active: net[0] === "yes",
                        strength: parseInt(net[1]),
                        frequency: parseInt(net[2]),
                        ssid: net[3]?.replace(rep2, ":") ?? "",
                        bssid: net[4]?.replace(rep2, ":") ?? "",
                        security: net[5] || ""
                    };
                }).filter(n => n.ssid && n.ssid.length > 0);

                // Group networks by SSID and prioritize connected ones
                const networkMap = new Map();
                for (const network of allNetworks) {
                    const existing = networkMap.get(network.ssid);
                    if (!existing) {
                        networkMap.set(network.ssid, network);
                    } else {
                        // Prioritize active/connected networks
                        if (network.active && !existing.active) {
                            networkMap.set(network.ssid, network);
                        } else if (!network.active && !existing.active) {
                            // If both are inactive, keep the one with better signal
                            if (network.strength > existing.strength) {
                                networkMap.set(network.ssid, network);
                            }
                        }
                        // If existing is active and new is not, keep existing
                    }
                }

                const wifiNetworks = Array.from(networkMap.values());

                const rNetworks = root.wifiNetworks;

                const destroyed = rNetworks.filter(rn => !wifiNetworks.find(n => n.frequency === rn.frequency && n.ssid === rn.ssid && n.bssid === rn.bssid));
                // Keep an in-flight/password target alive until its operation completes.
                for (const network of destroyed) {
                    if (network === root.wifiConnectTarget || network.askingPassword) {
                        network.lastIpcObject = Object.assign({}, network.lastIpcObject, {active: false});
                        continue;
                    }
                    rNetworks.splice(rNetworks.indexOf(network), 1).forEach(n => n.destroy());
                }

                for (const network of wifiNetworks) {
                    const match = rNetworks.find(n => n.frequency === network.frequency && n.ssid === network.ssid && n.bssid === network.bssid);
                    if (match) {
                        match.lastIpcObject = network;
                    } else {
                        rNetworks.push(apComp.createObject(root, {
                            lastIpcObject: network
                        }));
                    }
                }
            }
        }
    }

    Component {
        id: apComp

        WifiAccessPoint {}
    }
}
