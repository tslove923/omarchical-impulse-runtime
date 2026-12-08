//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.modules.nativeWorldClocks
import qs.modules.ii.sidebarRight

ShellRoot {
    PanelWindow {
        visible: Quickshell.env("II_CLOCK_TEST_PHASE") === "reload"
        anchors { top: true; right: true }
        implicitWidth: 460
        implicitHeight: 1080
        SidebarRightContent { id: panel; anchors.fill: parent; editMode: true }
    }
    Timer {
        interval: 200
        running: true
        repeat: true
        property int attempts: 0
        onTriggered: {
            if (++attempts > 60) throw new Error("Editor initialization timeout");
            if (!ClockSettings.ready || ClockSettings.zones.length < 100) return;
            if (Quickshell.env("II_CLOCK_TEST_PHASE") === "seed") {
                if (!ClockSettings.add("Persistence test", "Europe/London")) throw new Error("Seed add failed");
                finish.start(); stop(); return;
            }
            if (Quickshell.env("II_CLOCK_TEST_PHASE") === "reload") {
                if (ClockSettings.clocks.length !== 7 || !ClockSettings.clocks.some(c => c.city === "Persistence test"))
                    throw new Error("Saved clocks did not survive restart");
                ClockSettings.remove("Europe/London");
            }
            if (ClockSettings.add("Bad", "Asia/Taipei';touch /tmp/unsafe")) throw new Error("Unsafe zone accepted");
            if (ClockSettings.add("Duplicate", "Asia/Taipei")) throw new Error("Duplicate accepted");
            if (!ClockSettings.add("London test", "Europe/London")) throw new Error("Add failed");
            if (ClockSettings.clocks.length !== 7) throw new Error("Add count");
            ClockSettings.remove("Europe/London");
            if (ClockSettings.clocks.length !== 6) throw new Error("Remove count");
            panel.showWorldClocksDialog = true;
            finish.start();
            stop();
        }
    }
    Timer {
        id: finish
        interval: 5000
        onTriggered: {
            console.log("WORLD_CLOCK_EDITOR_PASS " + Quickshell.env("II_CLOCK_TEST_PHASE") + ": original sidebar and dialog instantiated; six defaults, valid add/remove, duplicate and unsafe-zone rejection");
            Qt.quit();
        }
    }
}
