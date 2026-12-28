import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

ScrollView {
    id: scroll
    default property alias body: column.data
    property string subtitle
    contentWidth: availableWidth
    clip: true
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    padding: 28
    rightPadding: 32

    function scrollToTop() {
        if (contentItem) contentItem.contentY = contentItem.originY
    }

    ColumnLayout {
        id: column
        width: Math.min(scroll.availableWidth, 840)
        x: Math.max(0, (scroll.availableWidth - width) / 2)
        spacing: 17

        SettingText {
            text: scroll.subtitle
            subdued: true
            Layout.fillWidth: true
            Layout.bottomMargin: 3
            visible: text.length > 0
        }
    }
}
