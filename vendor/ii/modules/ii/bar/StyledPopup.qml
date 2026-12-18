import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

LazyLoader {
    id: root

    // Optional native host placement; upstream defaults are unchanged.
    property var nativeSlot: null
    property Item hoverTarget
    default property Item contentItem
    property real popupBackgroundMargin: 0

    active: hoverTarget && hoverTarget.containsMouse && (!nativeSlot || nativeSlot.shown !== false)

    component: PanelWindow {
        id: popupWindow
        color: "transparent"
        screen: root.hoverTarget?.QsWindow.window?.screen ?? Quickshell.screens[0]

        anchors.left: root.nativeSlot ? root.nativeSlot.position !== "right" : !Config.options.bar.vertical || (Config.options.bar.vertical && !Config.options.bar.bottom)
        anchors.right: root.nativeSlot ? root.nativeSlot.position === "right" : Config.options.bar.vertical && Config.options.bar.bottom
        anchors.top: root.nativeSlot ? root.nativeSlot.position !== "bottom" : Config.options.bar.vertical || (!Config.options.bar.vertical && !Config.options.bar.bottom)
        anchors.bottom: root.nativeSlot ? root.nativeSlot.position === "bottom" : !Config.options.bar.vertical && Config.options.bar.bottom

        implicitWidth: popupBackground.implicitWidth + Appearance.sizes.elevationMargin * 2 + root.popupBackgroundMargin
        implicitHeight: popupBackground.implicitHeight + Appearance.sizes.elevationMargin * 2 + root.popupBackgroundMargin

        mask: Region {
            item: popupBackground
        }

        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        margins {
            left: {
                if (root.nativeSlot) return root.nativeSlot.position === "left" ? root.nativeSlot.x + root.nativeSlot.w : Math.max(0, Math.min(popupWindow.screen.width - popupWindow.width, root.nativeSlot.x + (root.nativeSlot.w - popupWindow.width) / 2));
                if (!Config.options.bar.vertical) return root.QsWindow?.mapFromItem(
                    root.hoverTarget, 
                    (root.hoverTarget.width - popupBackground.implicitWidth) / 2, 0
                ).x;
                return Appearance.sizes.verticalBarWidth
            }
            top: {
                if (root.nativeSlot) return root.nativeSlot.position === "top" ? root.nativeSlot.y + root.nativeSlot.h : Math.max(0, Math.min(popupWindow.screen.height - popupWindow.height, root.nativeSlot.y + (root.nativeSlot.h - popupWindow.height) / 2));
                if (!Config.options.bar.vertical) return Appearance.sizes.barHeight;
                return root.QsWindow?.mapFromItem(
                    root.hoverTarget, 
                    (root.hoverTarget.height - popupBackground.implicitHeight) / 2, 0
                ).y;
            }
            right: root.nativeSlot ? popupWindow.screen.width - root.nativeSlot.x : Appearance.sizes.verticalBarWidth
            bottom: root.nativeSlot ? popupWindow.screen.height - root.nativeSlot.y : Appearance.sizes.barHeight
        }
        WlrLayershell.namespace: "quickshell:popup"
        WlrLayershell.layer: WlrLayer.Overlay

        StyledRectangularShadow {
            target: popupBackground
        }

        Rectangle {
            id: popupBackground
            readonly property real margin: 10
            anchors {
                fill: parent
                leftMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.left)
                rightMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.right)
                topMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.top)
                bottomMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.bottom)
            }
            implicitWidth: root.contentItem.implicitWidth + margin * 2
            implicitHeight: root.contentItem.implicitHeight + margin * 2
            color: Appearance.m3colors.m3surfaceContainer
            radius: Appearance.rounding.small
            children: [root.contentItem]

            border.width: 1
            border.color: Appearance.colors.colLayer0Border
        }
    }
}
