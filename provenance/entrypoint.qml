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
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.ii.sidebarRight
import qs.modules.ii.notificationPopup
import qs.modules.ii.regionSelector
import qs.modules.ii.onScreenKeyboard
import qs.modules.nativeMediaBridge
import qs.modules.nativeClockBridge
import qs.modules.nativeWorkspacesBridge
import qs.modules.ii.sessionScreen

ShellRoot {
    id: runtimeRoot
    // Omarchy launches the saver on a special workspace; normal fullscreen
    // checks only see the underlying workspace. Hide until the last saver exits.
    readonly property bool saverActive: ToplevelManager.toplevels.values.some(t => t?.appId === "org.omarchy.screensaver")
        || Hyprland.toplevels.values.some(t => t?.lastIpcObject?.class === "org.omarchy.screensaver")
    readonly property var elements: (Quickshell.env("II_NATIVE_FEATURES") || "").split(",")
    IpcHandler {
        target: "nativeRuntime"
        function build(): string { return Quickshell.env("II_NATIVE_BUILD") || ""; }
        function features(): string { return Quickshell.env("II_NATIVE_FEATURES") || ""; }
    }
    LazyLoader {
        active: Config.ready
        component: Scope {
            LazyLoader { active: elements.includes("clock"); component: NativeClockBridge { saverActive: runtimeRoot.saverActive } }
            LazyLoader { active: elements.includes("mpris"); component: NativeMediaBridge { saverActive: runtimeRoot.saverActive } }
            LazyLoader { active: elements.includes("workspaces"); component: NativeWorkspacesBridge { saverActive: runtimeRoot.saverActive } }
        }
    }
    LazyLoader {
        active: Config.ready && elements.includes("control-center")
        component: Scope {
            Component.onCompleted: {
                MaterialThemeLoader.reapplyTheme();
                Hyprsunset.load();
            }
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
