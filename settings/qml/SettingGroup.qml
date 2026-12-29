import QtQuick
import QtQuick.Layouts
import "."

ColumnLayout {
    id: group
    default property alias rows: rows.data
    property string title: ""
    Layout.fillWidth: true
    spacing: 7

    SettingText {
        visible: group.title.length > 0
        text: group.title
        font.pixelSize: 14
        font.weight: Font.DemiBold
        Layout.fillWidth: true
        Layout.leftMargin: Theme.sectionPadding
        Layout.rightMargin: Theme.sectionPadding
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: rows.implicitHeight + 2
        radius: 14
        color: Theme.surface
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            id: rows
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
            spacing: 0
        }
    }
}
