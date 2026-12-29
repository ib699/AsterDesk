import QtQuick
import QtQuick.Layouts
import "."

RowLayout {
    default property alias actions: buttons.data
    property string label
    property string detail
    property real controlsWidth: -1
    property real actionInset: 0
    spacing: 13
    Layout.fillWidth: true
    ColumnLayout {
        spacing: 4
        Layout.fillWidth: true
        SettingText { text: label; Layout.fillWidth: true; font.weight: Font.DemiBold }
        SettingText { text: detail; visible: text.length > 0; Layout.fillWidth: true; subdued: true; font.pixelSize: 12 }
    }
    RowLayout {
        id: buttons
        spacing: Theme.actionGap
        Layout.preferredWidth: controlsWidth
        Layout.rightMargin: actionInset
    }
}
