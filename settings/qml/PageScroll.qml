import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

ScrollView {
    id: scroll
    default property alias body: column.data
    contentWidth: availableWidth
    clip: true
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    padding: Theme.pagePadding
    rightPadding: Theme.pageRightPadding
    readonly property real columnWidth: column.width

    function scrollToTop() {
        if (contentItem) contentItem.contentY = contentItem.originY
    }

    ColumnLayout {
        id: column
        width: Math.min(scroll.availableWidth, Theme.pageWidth)
        x: Math.max(0, (scroll.availableWidth - width) / 2)
        spacing: 17
    }
}
