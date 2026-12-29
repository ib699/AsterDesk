import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls

Controls.AbstractButton {
    id: control
    required property var session
    required property string symbol
    property bool selected: false
    readonly property bool iconOnly: text.length === 0

    implicitWidth: iconOnly ? 31 : 64
    implicitHeight: iconOnly ? 31 : 47
    padding: 0
    hoverEnabled: true

    contentItem: ColumnLayout {
        spacing: 2
        Item { Layout.fillHeight: true }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: control.symbol
            color: control.selected ? control.session.accent : control.session.fg
            font.family: control.session.nerdFont
            font.pixelSize: control.iconOnly ? 16 : 19
        }
        Text {
            visible: !control.iconOnly
            Layout.fillWidth: true
            text: control.text
            color: control.selected ? control.session.accent : control.session.muted
            font.family: control.session.uiFont
            font.pixelSize: 11
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
        Item { Layout.fillHeight: true }
    }

    background: Rectangle {
        radius: 9
        color: control.selected || control.hovered || control.down ? Qt.tint(control.session.bg,
            Qt.rgba(control.session.accent.r, control.session.accent.g, control.session.accent.b, control.selected ? 0.17 : 0.11))
            : "transparent"
        border.color: control.visualFocus ? control.session.accent : "transparent"
        Behavior on color { ColorAnimation { duration: 130 } }
    }
}
