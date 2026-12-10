pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common

Singleton {
    id: root
    property bool ready: false
    property var zones: []
    property var clocks: [
        {city: "Chandler, AZ", tz: "America/Phoenix", flag: "🇺🇸"},
        {city: "San José, CR", tz: "America/Costa_Rica", flag: "🇨🇷"},
        {city: "Penang, MY", tz: "Asia/Kuala_Lumpur", flag: "🇲🇾"},
        {city: "Haifa, IL", tz: "Asia/Jerusalem", flag: "🇮🇱"},
        {city: "Bangalore, IN", tz: "Asia/Kolkata", flag: "🇮🇳"},
        {city: "Taipei, TW", tz: "Asia/Taipei", flag: "🇹🇼"}
    ]
    // The original clock renderer interpolates tz into a shell command. Only
    // system-catalog zones with this restricted alphabet may reach that renderer.
    function safeZone(zone) {
        return typeof zone === "string" && /^[A-Za-z0-9_+\/-]+$/.test(zone)
            && zone.indexOf("..") < 0;
    }
    function save() { saveDebounce.restart(); }
    Timer {
        id: saveDebounce
        interval: 150
        onTriggered: clockFile.setText(JSON.stringify(root.clocks, null, 2))
    }
    function add(city, zone) {
        if (!ready || !safeZone(zone) || zones.indexOf(zone) < 0 || clocks.some(c => c.tz === zone)) return false;
        const label = city.trim() || zone.split("/").pop().replace(/_/g, " ");
        clocks = clocks.concat([{city: label.slice(0, 80), tz: zone, flag: "🌐"}]);
        save();
        return true;
    }
    function remove(zone) {
        if (!ready) return;
        clocks = clocks.filter(c => c.tz !== zone);
        save();
    }
    FileView {
        id: clockFile
        path: Directories.shellConfig + "/world-clocks.json"
        onLoaded: {
            try {
                const saved = JSON.parse(text());
                if (!Array.isArray(saved) || !saved.every(c => root.safeZone(c.tz) && typeof c.city === "string"))
                    throw new Error("Invalid clock list");
                root.clocks = saved.map(c => ({city: c.city.slice(0, 80), tz: c.tz, flag: typeof c.flag === "string" ? c.flag : "🌐"}));
            } catch (error) { console.warn("World clocks: keeping defaults; " + error); }
            root.ready = true;
        }
        onLoadFailed: error => {
            root.ready = true;
            if (error === FileViewError.FileNotFound) root.save();
            else console.warn("World clocks: could not read saved clocks: " + error);
        }
    }
    Process {
        command: ["timedatectl", "list-timezones"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.zones = text.trim().split("\n").filter(z => root.safeZone(z));
        }
    }
}
