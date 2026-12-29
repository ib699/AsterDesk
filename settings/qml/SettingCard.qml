import QtQuick
import QtQuick.Layouts
import "."

Rectangle {
    default property alias content: body.data
    Layout.fillWidth: true
    implicitHeight: body.implicitHeight + 2 * Theme.sectionPadding
    implicitWidth: body.implicitWidth + 2 * Theme.sectionPadding
    color: Theme.surface
    radius: 17
    border.color: Theme.border
    border.width: 1
    ColumnLayout {
        id: body
        width: parent.width - 2 * Theme.sectionPadding
        x: Theme.sectionPadding
        y: Theme.sectionPadding
        spacing: 9
    }
}
