import QtQuick
import QtQuick.Layouts

RowLayout {
    id: meter
    required property var session
    required property string icon
    required property string value
    property string hint: ""
    property color ink: session.fg
    property int iconSize: 23
    spacing: 6
    Accessible.role: Accessible.StaticText
    Accessible.name: hint + (value.length > 0 ? ": " + value : "")

    Text {
        text: meter.icon
        font.family: meter.session.nerdFont
        font.pixelSize: meter.iconSize
        color: meter.ink
        Layout.alignment: Qt.AlignVCenter
    }
    Text {
        visible: meter.value.length > 0
        text: meter.value
        font.family: meter.session.nerdFont
        font.pixelSize: 15
        color: meter.ink
        Layout.alignment: Qt.AlignVCenter
    }
}
