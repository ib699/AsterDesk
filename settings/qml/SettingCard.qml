import QtQuick
import QtQuick.Layouts
import "."

Rectangle {
    default property alias content: body.data
    implicitHeight: body.implicitHeight + 32
    implicitWidth: body.implicitWidth + 32
    color: Theme.surface
    radius: 17
    border.color: Theme.border
    border.width: 1
    ColumnLayout {
        id: body
        width: parent.width - 32
        x: 16
        y: 16
        spacing: 9
    }
}
