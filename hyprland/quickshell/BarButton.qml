import QtQuick
import QtQuick.Controls.Basic as Controls

Controls.AbstractButton {
    id: button
    required property var session
    property bool glyph: true
    property bool selected: false
    property int textSize: 22
    property color ink: session.accent
    property string hint: ""
    signal secondaryClicked()

    implicitWidth: Math.max(26, caption.implicitWidth + 10)
    implicitHeight: session.barHeight
    hoverEnabled: true
    Accessible.name: hint || text

    contentItem: Text {
        id: caption
        text: button.text
        font.family: button.glyph ? button.session.nerdFont : button.session.uiFont
        font.pixelSize: button.textSize
        font.weight: button.glyph ? Font.Normal : Font.DemiBold
        color: button.hovered || button.down ? button.session.fg : button.ink
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
    }
    background: Rectangle {
        anchors.fill: parent
        anchors.topMargin: 5
        anchors.bottomMargin: 5
        radius: 7
        color: button.selected || button.down || button.activeFocus
            ? Qt.rgba(button.session.accent.r, button.session.accent.g, button.session.accent.b, 0.18)
            : "transparent"
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: button.secondaryClicked()
    }
}
