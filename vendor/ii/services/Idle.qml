pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Omarchy owns idle policy, including persistence across restarts. Do not
// create a second compositor inhibitor or restore II's old Persistent bit.
Singleton {
    id: root
    readonly property string dir: Quickshell.env("HOME") + "/.local/state/omarchy/indicators"
    property bool inhibit: false
    function toggleInhibit(active = null) {
        if (writer.running) return
        writer.command = ["omarchy-shell", "idle", active === null ? "toggle" : (active ? "disable" : "enable")]
        writer.running = true
    }
    Process {
        id: writer
        onExited: code => {
            if (code !== 0) console.warn("Omarchy idle IPC failed", code)
            refresh.restart()
        }
    }
    FileView {
        id: watcher
        path: root.dir
        watchChanges: true
        printErrors: false
        onFileChanged: refresh.restart()
    }
    Timer {
        id: refresh
        interval: 100
        onTriggered: if (probe.running) restart(); else probe.running = true
    }
    Process {
        id: probe
        command: ["test", "-f", root.dir + "/stay-awake"]
        running: true
        onExited: code => { root.inhibit = code === 0; watcher.reload() }
    }
    IpcHandler {
        target: "nativeIdle"
        function stayAwake(): bool { return root.inhibit }
        function toggle(): void { root.toggleInhibit() }
    }
}
