import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets

WindowDialog {
    id: root
    objectName: "worldClocksDialog"
    backgroundHeight: Math.min(740, height - 48)
    property string selectedZone: ""
    WindowDialogTitle { text: "World clocks" }
    WindowDialogSeparator {}
    StyledText { text: "Your clocks"; font.bold: true }
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(180, contentHeight)
        clip: true
        model: ClockSettings.clocks
        delegate: RowLayout {
            required property var modelData
            width: ListView.view.width
            StyledText { text: modelData.flag + " " + modelData.city; Layout.fillWidth: true; elide: Text.ElideRight }
            DialogButton {
                buttonText: "Remove"
                onClicked: ClockSettings.remove(modelData.tz)
            }
        }
    }
    WindowDialogSeparator {}
    StyledText {
        visible: ClockSettings.zones.length === 0
        text: "Timezone catalog unavailable. Check timedatectl."
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
    }
    MaterialTextField {
        id: zoneSearch
        objectName: "worldClockSearch"
        Layout.fillWidth: true
        placeholderText: "Search city or timezone"
        onTextChanged: root.selectedZone = ""
    }
    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 70
        clip: true
        model: ClockSettings.zones.filter(z => z.toLowerCase().replace(/_/g, " ").indexOf(zoneSearch.text.trim().toLowerCase()) >= 0 && !ClockSettings.clocks.some(c => c.tz === z))
        delegate: DialogButton {
            required property string modelData
            width: ListView.view.width
            buttonText: (root.selectedZone === modelData ? "✓ " : "") + modelData.replace(/_/g, " ")
            onClicked: root.selectedZone = modelData
        }
    }
    MaterialTextField {
        id: cityName
        objectName: "worldClockName"
        Layout.fillWidth: true
        placeholderText: "Display name (optional)"
    }
    WindowDialogButtonRow {
        DialogButton {
            buttonText: "Add clock"
            enabled: ClockSettings.ready && root.selectedZone !== ""
            onClicked: {
                if (ClockSettings.add(cityName.text, root.selectedZone)) {
                    cityName.text = "";
                    zoneSearch.text = "";
                    root.selectedZone = "";
                }
            }
        }
        Item { Layout.fillWidth: true }
        DialogButton { buttonText: "Done"; onClicked: root.dismiss() }
    }
}
