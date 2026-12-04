import QtQuick
import Quickshell.Io

// One service, not one child per bar/monitor.
Item {
    id: root
    readonly property string launcher: decodeURIComponent(Qt.resolvedUrl("../bin/ii-control-center").toString().replace(/^file:\/\//, ""))
    property int failures: 0
    Process {
        id: runtime
        command: ["python3", root.launcher, "serve"]
        running: true
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 && root.failures++ < 3) retry.restart();
        }
    }
    Timer { id: retry; interval: 3000; onTriggered: runtime.running = true }
}
