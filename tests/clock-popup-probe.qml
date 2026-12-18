import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.ii.bar
ShellRoot {
    id: root
    property var slot: ({x:100,y:0,w:180,h:32,position:'top',shown:true})
    PanelWindow {
        id: host
        visible: false
        screen: Quickshell.screens[0]
        implicitWidth: 180
        implicitHeight: 32
        Item { id: hover; width: 180; height: 32; property bool containsMouse: true }
        ClockWidgetPopup { id: popup; hoverTarget: hover; nativeSlot: root.slot }
    }
    IpcHandler {
        target: 'clockProbe'
        function edge(position: string): void {
            const screen = host.screen;
            root.slot = {x:position === 'right' ? screen.width-40 : position === 'left' ? 0 : 100,
                y:position === 'bottom' ? screen.height-32 : position === 'top' ? 0 : 200,
                w:position === 'left' || position === 'right' ? 40 : 180,
                h:position === 'left' || position === 'right' ? 100 : 32,
                position:position,shown:true};
        }
        function hide(): void { root.slot=Object.assign({},root.slot,{shown:false}); }
        function state(): string {
            const w=popup.item;
            return JSON.stringify({active:popup.active,loaded:!!w,width:w?.width,height:w?.height,
                screen:w?.screen.name,screenWidth:w?.screen.width,screenHeight:w?.screen.height,left:w?.anchors.left,right:w?.anchors.right,top:w?.anchors.top,bottom:w?.anchors.bottom,
                margins:w?.margins,date:popup.formattedDate,uptime:popup.formattedUptime,todos:popup.todosSection});
        }
    }
}
