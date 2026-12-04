// Run only as shell.qml in an isolated temporary copy of vendor/ii.
import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.models.quickToggles
import qs.modules.ii.sidebarRight.quickToggles.androidStyle
import qs.modules.ii.sidebarRight.wifiNetworks
import qs.modules.ii.sidebarRight.bluetoothDevices
import qs.modules.ii.sidebarRight.volumeMixer
import qs.modules.ii.sidebarRight.nightLight
import qs.modules.ii.sidebarRight.calendar
import qs.modules.ii.sidebarRight.todo

ShellRoot {
    id: root
    property int phase: 0
    property var created: []
    property var dialogs: []
    function make(path, props) {
        const component = Qt.createComponent(path);
        if (component.status !== Component.Ready) {
            console.error("COMPONENT_PROBE_FAIL: " + path + ": " + component.errorString());
            Qt.exit(1);
            return null;
        }
        const object = component.createObject(canvas, props || {});
        if (!object) {
            console.error("COMPONENT_PROBE_FAIL: creating " + path + ": " + component.errorString());
            Qt.exit(1);
            return null;
        }
        created.push(object);
        console.log("COMPONENT_CREATED: " + path);
        return object;
    }
    PanelWindow {
        id: probeWindow
        visible: false
        screen: Quickshell.screens[0]
        implicitWidth: 900
        implicitHeight: 900
        Item { id: canvas; width: 900; height: 900 }
    }
    Timer {
        interval: 700
        running: true
        repeat: true
        onTriggered: {
            if (!Config.ready) return;
            if (root.phase === 0) {
                const names = ["AntiFlashbang", "Audio", "Bluetooth", "CloudflareWarp", "ColorPicker", "DarkMode", "EasyEffects", "GameMode", "IdleInhibitor", "Mic", "MusicRecognition", "Network", "NightLight", "Notification", "OnScreenKeyboard", "PowerProfiles", "ScreenSnip"];
                for (let i = 0; i < names.length; i++) {
                    root.make("modules/common/models/quickToggles/" + names[i] + "Toggle.qml");
                    const tile = names[i] === "MusicRecognition" ? "AndroidMusicRecognition" : names[i] === "PowerProfiles" ? "AndroidPowerProfileToggle" : "Android" + names[i] + "Toggle";
                    root.make("modules/ii/sidebarRight/quickToggles/androidStyle/" + tile + ".qml", {
                        buttonIndex: i, buttonData: {size: 2, type: names[i]}, expandedSize: true,
                        baseCellWidth: 70, baseCellHeight: 60, cellSpacing: 4, cellSize: 2
                    });
                }
                const paths = ["wifiNetworks/WifiDialog.qml", "bluetoothDevices/BluetoothDialog.qml", "volumeMixer/VolumeDialog.qml", "volumeMixer/VolumeDialog.qml", "nightLight/NightLightDialog.qml"];
                for (let j = 0; j < paths.length; j++) {
                    const props = {width: 900, height: 900};
                    if (j === 2 || j === 3) props.isSink = j === 2;
                    if (j === 4) props.screen = probeWindow.screen;
                    const dialog = root.make("modules/ii/sidebarRight/" + paths[j], props);
                    if (dialog) {
                        dialog.dismiss.connect(() => dialog.show = false);
                        dialog.show = true;
                        root.dialogs.push(dialog);
                    }
                }
                root.make("modules/ii/sidebarRight/calendar/CalendarWidget.qml");
                root.make("modules/ii/sidebarRight/todo/TodoWidget.qml", {width: 400, height: 600});
            } else if (root.phase === 2) {
                for (let dialog of root.dialogs) dialog.dismiss();
            } else if (root.phase === 3) {
                if (root.created.length !== 41 || root.dialogs.some(dialog => dialog.show)) {
                    console.error("COMPONENT_PROBE_FAIL: component count or dismiss state");
                    Qt.exit(1);
                    return;
                }
                console.log("COMPONENT_PROBE_PASS: 17 models, 17 Android tiles, 5 dialogs, calendar, todos; no actions invoked");
                Qt.quit();
            }
            root.phase++;
        }
    }
}
