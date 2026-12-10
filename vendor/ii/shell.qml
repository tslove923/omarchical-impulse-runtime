//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

// Startup adapter: imported components/services are original Illogical Impulse.
// Documented integration changes are recorded in integration-patches.json.
// No second bar, wallpaper manager, conflict killer, polkit agent or lock screen
// starts alongside Omarchy.
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.ii.sidebarRight
import qs.modules.ii.notificationPopup
import qs.modules.ii.regionSelector
import qs.modules.ii.onScreenKeyboard
import qs.modules.nativeMediaBridge
import qs.modules.nativeWorkspacesBridge
import qs.modules.ii.sessionScreen

ShellRoot {
    Component.onCompleted: {
        MaterialThemeLoader.reapplyTheme();
        Hyprsunset.load();
    }
    LazyLoader {
        active: Config.ready
        component: Scope {
            NativeMediaBridge {}
            NativeWorkspacesBridge {}
            SidebarRight {}
            NotificationPopup {}
            RegionSelector {}
            OnScreenKeyboard {}
            SessionScreen {}
        }
    }
    IpcHandler {
        target: "nativeControlCenter"
        function quit(): void { Qt.quit(); }
        function ready(): bool { return Config.ready; }
        function isOpen(): bool { return GlobalStates.sidebarRightOpen; }
    }
}
