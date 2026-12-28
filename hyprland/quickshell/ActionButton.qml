import QtQuick
import QtQuick.Controls.Basic as Controls

Controls.AbstractButton {
    id: control
    required property var session
    property bool selected: false
    property bool primary: false
    property bool danger: false
    property color highlight: session.accent
    property int textSize: 14
    hoverEnabled: true
    padding: 9
    implicitWidth: Math.max(28, contentItem.implicitWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(33, contentItem.implicitHeight + 10)

    contentItem: Text {
        text: control.text
        color: control.primary ? control.session.bg : control.danger ? control.session.red : control.session.fg
        opacity: control.enabled ? 1 : 0.5
        font.family: control.session.uiFont
        font.pixelSize: control.textSize
        font.weight: control.primary || control.selected ? Font.DemiBold : Font.Normal
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    background: Rectangle {
        radius: 8
        color: control.primary ? control.session.accent
            : control.hovered || control.selected ? Qt.tint(control.session.surface, Qt.rgba(control.highlight.r, control.highlight.g, control.highlight.b, 0.18))
            : control.session.surface
        border.color: control.activeFocus || control.selected ? control.highlight
            : Qt.rgba(control.session.fg.r, control.session.fg.g, control.session.fg.b, 0.14)
        opacity: control.enabled ? 1 : 0.65
    }
}
