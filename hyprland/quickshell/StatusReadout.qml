import QtQuick
import QtQuick.Layouts

RowLayout {
    id: meter
    required property var session
    spacing: 6
    Accessible.role: Accessible.StaticText
    Accessible.name: (session.charging ? "Charging, " : "Battery, ") + session.charge + "%"

    BatteryIcon {
        id: icon
        session: meter.session
        Layout.alignment: Qt.AlignVCenter
    }
    Text {
        text: meter.session.charge + "%"
        font.family: meter.session.nerdFont
        font.pixelSize: 15
        color: icon.ink
        Layout.alignment: Qt.AlignVCenter
    }
}
