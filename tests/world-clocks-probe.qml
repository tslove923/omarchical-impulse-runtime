//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.modules.ii.sidebarRight

ShellRoot {
    WorldClocks {
        id: clocks
        width: 440
        height: implicitHeight
        visible: false
    }
    Timer {
        interval: 100
        running: true
        repeat: true
        property int attempts: 0
        onTriggered: {
            if (++attempts > 100) throw new Error("World clocks never resolved");
            if (Object.keys(clocks.tzTimes).length !== 6) return;
            const expected = ["America/Phoenix", "America/Costa_Rica", "Asia/Kuala_Lumpur", "Asia/Jerusalem", "Asia/Kolkata", "Asia/Taipei"];
            for (const zone of expected) {
                if (!/^\d{1,2}:\d{2} [AP]M\|\d{2}\|[+-]\d{4}$/.test(clocks.tzTimes[zone]))
                    throw new Error("Unresolved clock for " + zone);
            }
            const offsets = clocks.sortedClocks.map(clock => clocks.tzOffsets[clock.tz]);
            for (let i = 1; i < offsets.length; ++i)
                if (offsets[i] < offsets[i - 1]) throw new Error("World clocks are not sorted by UTC offset");
            console.log("WORLD_CLOCKS_PASS: six original cities resolved and sorted by UTC offset");
            Qt.quit();
        }
    }
}
