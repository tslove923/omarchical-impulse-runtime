pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.modules.ii.bar as OriginalBar

Scope {
    id: root
    property var slots: ({})
    property int tick: 0
    property var states: ({})
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.tick++ }
    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            id: panel
            required property var modelData
            screen: modelData
            readonly property var slot: root.slots[modelData.name]
            visible: !!slot && slot.shown !== false && root.tick - slot.tick < 4
            anchors { top: true; left: true }
            margins { left: slot?.x ?? 0; top: slot?.y ?? 0 }
            implicitWidth: slot?.w ?? 126
            implicitHeight: slot?.h ?? 30
            color: 'transparent'
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            WlrLayershell.namespace: 'quickshell:nativeWorkspaces'
            // Host reloads must not cover this separate bar surface either.
            WlrLayershell.layer: WlrLayer.Overlay
            OriginalBar.Workspaces {
                id: workspaces
                anchors.centerIn: parent
                vertical: slot?.vertical ?? false
                requestedCount: slot?.count ?? 7
                hostShowAppIcons: slot?.icons ?? true
                // Compact host presentation; retain upstream masks and animations.
                workspaceButtonWidth: slot?.vertical ? Math.min(panel.width, 18) : Math.min(18, panel.width / renderedCount)
                onImplicitWidthChanged: record.restart()
                onRenderedStateChanged: record.restart()
            }
            Timer {
                id: record
                interval: 30
                onTriggered: {
                    const next = Object.assign({}, root.states);
                    next[modelData.name] = JSON.parse(workspaces.renderedState);
                    root.states = next;
                }
            }
        }
    }
    IpcHandler {
        target: 'nativeWorkspaces'
        function geometry(name: string, x: int, y: int, w: int, h: int, count: int, icons: string, vertical: string): int {
            const next = Object.assign({}, root.slots);
            next[name] = {x: Math.max(0,x), y: Math.max(0,y), w: w, h: h, count: Math.max(1,Math.min(10,count)), icons: icons === 'true', vertical: vertical === 'true', tick: root.tick};
            root.slots = next;
            return 18 * (root.states[name]?.count ?? next[name].count);
        }
        function hide(name: string): void {
            if (!root.slots[name]) return;
            const next = Object.assign({}, root.slots);
            next[name] = Object.assign({}, next[name], {shown: false});
            root.slots = next;
        }
        function status(): string { return JSON.stringify({slots: root.slots, states: root.states}); }
    }
}
