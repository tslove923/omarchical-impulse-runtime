pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.modules.ii.bar as OriginalBar

Scope {
    id: root
    property bool saverActive: false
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
            visible: !root.saverActive && !!slot && slot.shown !== false && root.tick - slot.tick < 4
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
            Loader {
                id: renderer
                anchors.centerIn: parent
                property bool verticalOrientation: panel.slot?.vertical ?? false
                // Qt Grid can retain old axis measurements after a live flip.
                // Recreate the original renderer, not its visual implementation.
                onVerticalOrientationChanged: {
                    active = false;
                    Qt.callLater(() => { active = true; });
                }
                sourceComponent: Component {
                    OriginalBar.Workspaces {
                        vertical: renderer.verticalOrientation
                        requestedCount: panel.slot?.count ?? 7
                        hostShowAppIcons: panel.slot?.icons ?? true
                        // Keep slot pitch independent of transient host geometry.
                        workspaceButtonWidth: 18
                        onImplicitWidthChanged: record.restart()
                        onImplicitHeightChanged: record.restart()
                        onRenderedStateChanged: record.restart()
                        Component.onCompleted: record.restart()
                    }
                }
            }
            Timer {
                id: record
                interval: 30
                onTriggered: {
                    const workspaces = renderer.item;
                    if (!workspaces) return;
                    const state = JSON.parse(workspaces.renderedState);
                    const positions = [];
                    function visit(item) {
                        if (item.index !== undefined && item.wsId !== undefined)
                            positions.push({index: item.index, x: item.x, y: item.y});
                        for (const child of item.children || []) visit(child);
                    }
                    visit(workspaces);
                    state.layout = {vertical: workspaces.vertical,
                        slotSize: workspaces.workspaceButtonWidth, positions: positions};
                    const next = Object.assign({}, root.states);
                    next[modelData.name] = state;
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
