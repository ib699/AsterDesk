import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

ScrollView {
    id: scroll
    default property alias body: column.data
    property string title
    property string subtitle
    contentWidth: availableWidth
    clip: true
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    padding: 28
    rightPadding: 32

    ColumnLayout {
        id: column
        width: scroll.availableWidth
        spacing: 15
        ColumnLayout {
            spacing: 6
            Layout.fillWidth: true
            Layout.bottomMargin: 7
            SettingText { text: scroll.title; font.pixelSize: 34; font.weight: Font.DemiBold; Layout.fillWidth: true }
            SettingText { text: scroll.subtitle; subdued: true; Layout.fillWidth: true; visible: text.length > 0 }
        }
    }
}
