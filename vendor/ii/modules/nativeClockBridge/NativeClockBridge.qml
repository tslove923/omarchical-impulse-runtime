pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.modules.ii.bar as OriginalBar
import qs.modules.ii.verticalBar as OriginalVerticalBar

// The upstream components own the time, date, layout and tasks/uptime popup.
Scope {
    id: root
    property bool saverActive: false
    property var slots: ({})
    property var states: ({})
    property int tick: 0
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.tick++ }
    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            id: panel
            required property var modelData
            screen: modelData
            readonly property var slot: root.slots[modelData.name]
            readonly property var popupSlot: slot ? Object.assign({}, slot, {shown: panel.visible}) : null
            visible: !root.saverActive && !!slot && slot.shown !== false && root.tick - slot.tick < 4
            anchors { top: true; left: true }
            margins { left: slot?.x ?? 0; top: slot?.y ?? 0 }
            implicitWidth: slot?.w ?? 160
            implicitHeight: slot?.h ?? 32
            color: 'transparent'
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            WlrLayershell.namespace: 'quickshell:nativeClock'
            WlrLayershell.layer: WlrLayer.Overlay
            Loader {
                id: renderer
                anchors.centerIn: parent
                sourceComponent: panel.slot?.vertical ? verticalClock : horizontalClock
                onItemChanged: record.restart()
            }
            Component {
                id: horizontalClock
                OriginalBar.ClockWidget {
                    showDate: panel.slot?.showDate ?? true
                    timeText: Qt.formatDateTime(DateTime.clock.date, panel.slot?.format || 'h:mm ap')
                    dateText: Qt.formatDateTime(DateTime.clock.date, panel.slot?.dateFormat || 'ddd, MM/dd')
                    nativeSlot: panel.popupSlot
                    onImplicitWidthChanged: record.restart()
                    onTimeTextChanged: record.restart()
                    onDateTextChanged: record.restart()
                }
            }
            Component {
                id: verticalClock
                OriginalVerticalBar.VerticalClockWidget {
                    timeText: Qt.formatDateTime(DateTime.clock.date, panel.slot?.format || 'h:mm ap')
                    dateText: panel.slot?.showDate === false ? '' : Qt.formatDateTime(DateTime.clock.date, panel.slot?.dateFormat || 'ddd, MM/dd')
                    nativeSlot: panel.popupSlot
                    onImplicitHeightChanged: record.restart()
                    onTimeTextChanged: record.restart()
                    onDateTextChanged: record.restart()
                }
            }
            Timer {
                id: record
                interval: 40
                onTriggered: {
                    const item = renderer.item;
                    if (!item) return;
                    const next = Object.assign({}, root.states);
                    next[modelData.name] = {vertical: panel.slot?.vertical ?? false,
                        width: item.implicitWidth, height: item.implicitHeight,
                        time: item.timeText, date: item.dateText};
                    root.states = next;
                }
            }
        }
    }
    IpcHandler {
        target: 'nativeClock'
        function geometry(name: string, x: int, y: int, w: int, h: int, vertical: string, position: string, format: string, dateFormat: string, showDate: string): int {
            const next = Object.assign({}, root.slots);
            next[name] = {x: Math.max(0,x), y: Math.max(0,y), w: Math.max(1,w), h: Math.max(1,h),
                vertical: vertical === 'true', position: position, format: format,
                dateFormat: dateFormat, showDate: showDate === 'true', tick: root.tick};
            root.slots = next;
            const state = root.states[name];
            return Math.ceil(vertical === 'true' ? state?.height ?? 90 : state?.width ?? 160);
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
