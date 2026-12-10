pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services

// Compatibility only: original Workspaces.qml owns every painted item.
QtObject {
    id: root
    property var monitor
    property int requestedCount: 7
    property var blocks: ({})
    readonly property int activeWorkspace: monitor?.activeWorkspace?.id ?? 1
    readonly property int block: blocks[monitor?.name] ?? Math.floor((Math.max(1, activeWorkspace) - 1) / 10)
    // Keep the active workspace representable, including slots 8–10.
    readonly property int baseCount: Math.max(requestedCount, activeWorkspace > 0 && Math.floor((activeWorkspace - 1) / 10) === block ? (activeWorkspace - 1) % 10 + 1 : requestedCount)
    readonly property int activeIndex: ids.indexOf(activeWorkspace)
    readonly property int shownCount: ids.length
    readonly property var ids: {
        const result = Array.from({length: baseCount}, (_, i) => block * 10 + i + 1);
        if (activeWorkspace > 0 && !result.includes(activeWorkspace)) result.push(activeWorkspace);
        return result;
    }
    readonly property var liveMonitorData: HyprlandData.monitors.find(m => m.name === monitor?.name)
    readonly property string specialWorkspaceName: liveMonitorData?.specialWorkspace?.name.replace('special:', '') ?? ''
    readonly property bool specialWorkspaceActive: specialWorkspaceName !== ''
    readonly property int fakeWorkspace: -9999
    readonly property var occupied: ids.map(id => HyprlandData.windowList.some(w => w.workspace.id === id))
    readonly property var biggestWindow: ids.map(id => HyprlandData.biggestWindowForWorkspace(id))
    property real wheelAccumulator: 0
    property FileView blockFile: FileView {
        path: (Quickshell.env('II_NATIVE_ORIGINAL_STATE_HOME') || Quickshell.env('HOME') + '/.local/state') + '/omarchy/monitor-workspaces'
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const next = {};
            for (const line of text().split('\n')) {
                const fields = line.split('\t');
                if (fields.length >= 3 && fields[1]) next[fields[1]] = Number(fields[0]);
            }
            root.blocks = next;
        }
    }
    function iconFor(window) {
        if (!window?.class) return '';
        const entry = DesktopEntries.byId(window.class) || DesktopEntries.heuristicLookup(window.class);
        const name = entry?.icon || AppSearch.guessIcon(window.class);
        // Empty iconPath means no installed icon; retain original numeral.
        return name ? Quickshell.iconPath(name, true) : '';
    }
    function getWorkspaceIdAt(index) { return ids[Math.max(0, Math.min(ids.length - 1, index))]; }
    function focusAt(index) {
        const id = getWorkspaceIdAt(index);
        // New Omarchy supports monitor-local routing; absolute focus is the
        // upstream-compatible fallback when no monitor-block file exists.
        if (blocks[monitor?.name] !== undefined && Math.floor((id - 1) / 10) === block)
            Hyprland.dispatch('o.workspaces.focus(' + ((id - 1) % 10 + 1) + ', "' + monitor.name + '")');
        else Hyprland.dispatch('hl.dsp.focus({workspace = ' + id + '})');
    }
    function scroll(delta) {
        wheelAccumulator += delta;
        const steps = Math.trunc(wheelAccumulator / 120);
        if (!steps) return;
        wheelAccumulator -= steps * 120;
        focusAt(Math.max(0, Math.min(shownCount - 1, activeIndex - steps)));
    }
    property Connections events: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (['workspacev2', 'moveworkspacev2', 'changeworkspaceid', 'configreloaded', 'monitoradded', 'monitorremoved'].includes(event.name)) {
                Hyprland.refreshMonitors();
                Hyprland.refreshWorkspaces();
            }
        }
    }
}
