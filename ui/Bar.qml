import QtQuick
import Quickshell
import qs.Ui

BarWidget {
    id: root
    moduleName: "trevor.ii-native-control-center"
    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight
    readonly property string launcher: decodeURIComponent(Qt.resolvedUrl("../bin/ii-control-center").toString().replace(/^file:\/\//, ""))
    function send(action) { Quickshell.execDetached(["python3", launcher, action]); }

    BarIconButton {
        id: button
        anchors.fill: parent
        bar: root.bar
        slotSize: 27
        opticalSize: 16
        useActiveColor: false
        iconComponent: Component {
            Image {
                anchors.centerIn: parent
                source: "assets/illogical-impulse.svg"
                sourceSize.width: 16
                sourceSize.height: 16
                smooth: true
            }
        }
        onPressed: b => { if (b === Qt.LeftButton) root.send("toggle"); }
        onTooltipHoveredChanged: {
            if (tooltipHovered) hoverOpen.restart();
            else hoverOpen.stop();
        }
    }
    Timer { id: hoverOpen; interval: 400; onTriggered: root.send("open") }
}
